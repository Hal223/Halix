#!/usr/bin/env bash
# ai — switch the local AI stack (Ollama + Hermes) on and off, e.g. to free the
# GPU for games.
#
#   ai off | stop      stop Hermes' background gateway and Ollama (frees VRAM)
#   ai on  | start     start Ollama, preload the main model, check it's on the GPU
#   ai restart         off, then on (e.g. if Ollama fell back to the CPU)
#   ai status          what's running, what's loaded, VRAM in use (default)
#
# Installed by modules/services/ollama.nix (hal.ollama.enable). Starting and
# stopping ollama.service needs no password: a polkit rule there allows it.
set -euo pipefail

MODEL="${AI_MODEL:-qwen3.8:27b}" # set by the Nix module
API="http://127.0.0.1:11434"

# VRAM of the biggest GPU (the 7900 XTX, not the iGPU), as "used / total GiB".
vram() {
  local best_total=0 best_used=0 dev total used
  for dev in /sys/class/drm/card*/device; do
    [[ -r "$dev/mem_info_vram_total" ]] || continue
    total=$(<"$dev/mem_info_vram_total")
    used=$(<"$dev/mem_info_vram_used")
    if ((total > best_total)); then best_total=$total best_used=$used; fi
  done
  ((best_total)) || { echo "unknown"; return; }
  awk -v u="$best_used" -v t="$best_total" 'BEGIN { printf "%.1f / %.1f GiB", u/2^30, t/2^30 }'
}

ollama_up() { systemctl is-active --quiet ollama.service; }

stop_hermes() {
  # The Hermes CLI talks to a local gateway process; stop it so nothing keeps
  # calling Ollama. Fall back to its pid file if `hermes gateway stop` misses it.
  hermes gateway stop >/dev/null 2>&1 || true
  local pidfile="${HERMES_HOME:-$HOME/.hermes}/gateway.pid" pid
  if [[ -r "$pidfile" ]]; then
    pid=$(tr -dc '0-9' <"$pidfile")
    if [[ -n "$pid" ]] && grep -qa hermes "/proc/$pid/cmdline" 2>/dev/null; then
      kill -TERM "$pid" 2>/dev/null || true
    fi
  fi
}

cmd_off() {
  stop_hermes
  if ollama_up; then
    echo "Stopping Ollama..."
    systemctl stop ollama.service ollama-model-loader.service
  fi
  echo "AI off. GPU memory in use: $(vram)"
}

cmd_on() {
  if ! ollama_up; then
    echo "Starting Ollama..."
    systemctl start ollama.service
  fi
  for _ in $(seq 1 60); do
    curl -sf "$API/api/version" >/dev/null && break
    sleep 0.5
  done
  curl -sf "$API/api/version" >/dev/null || {
    echo "error: Ollama didn't come up; see: journalctl -u ollama -e" >&2
    exit 1
  }

  echo "Loading $MODEL..."
  curl -sf "$API/api/generate" -d "{\"model\":\"$MODEL\",\"keep_alive\":\"30m\"}" >/dev/null || {
    echo "error: couldn't load $MODEL (pulled? try: ollama pull $MODEL)" >&2
    exit 1
  }

  local where
  where=$(ollama ps | awk -v m="$MODEL" '$1 == m { for (i = 4; i <= NF; i++) if ($i ~ /GPU|CPU/) { print $(i-1), $i; exit } }')
  if [[ "$where" == "100% GPU" ]]; then
    echo "AI on: $MODEL loaded, 100% GPU ($(vram)). Run: hermes"
  else
    echo "warning: $MODEL is running as '${where:-unknown}', not 100% GPU." >&2
    echo "         If Ollama started on the CPU, run: ai restart" >&2
  fi
}

cmd_status() {
  if ollama_up; then
    echo "Ollama: running"
    ollama ps | sed 's/^/  /'
  else
    echo "Ollama: stopped"
  fi
  local pidfile="${HERMES_HOME:-$HOME/.hermes}/gateway.pid" pid
  pid=$([[ -r "$pidfile" ]] && tr -dc '0-9' <"$pidfile" || true)
  if [[ -n "$pid" ]] && grep -qa hermes "/proc/$pid/cmdline" 2>/dev/null; then
    echo "Hermes gateway: running (pid $pid)"
  else
    echo "Hermes gateway: not running"
  fi
  echo "GPU memory in use: $(vram)"
}

case "${1:-status}" in
off | stop) cmd_off ;;
on | start) cmd_on ;;
restart) cmd_off && cmd_on ;;
status) cmd_status ;;
-h | --help | help)
  cat <<EOF
Usage: ai [on|off|restart|status]
  off, stop    stop Hermes' gateway and Ollama, freeing the GPU (alias: game)
  on, start    start Ollama and preload $MODEL (alias: ai-on)
  restart      off then on, e.g. if Ollama fell back to the CPU
  status       what's running and GPU memory in use (default)
EOF
  ;;
*)
  echo "usage: ai {on|off|restart|status}" >&2
  exit 2
  ;;
esac
