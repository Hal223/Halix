#!/usr/bin/env bash
# bootstrap.sh — first-time setup of a fresh NixOS install from this Halix checkout.
#
# Run it from the cloned repo, as your normal user, after the NixOS installer:
#   git clone <halix repo> ~/Halix && ~/Halix/scripts/bootstrap.sh
#
# It checks the machine, detects hardware, asks a few questions, generates
# hosts/<name>/, then builds and switches to it. Nothing is written until you
# confirm the summary; re-running it for an existing host just builds/switches.
#
# Afterwards use `halix update` / `halix upgrade` / `halix clean` day to day.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Flakes may not be enabled yet on a fresh install.
export NIX_CONFIG="experimental-features = nix-command flakes${NIX_CONFIG:+
$NIX_CONFIG}"

DRY=0
HOST_ARG=""
usage() {
  cat <<EOF
Usage: $(basename "$0") [options]
  -n, --dry-run    Generate the host and build it, but don't switch
      --host NAME  Host name to create/use (skips the prompt)
  -h, --help       Show this help
EOF
}
while (($#)); do
  case "$1" in
  -n | --dry-run) DRY=1 ;;
  --host)
    HOST_ARG="${2:?--host needs a value}"
    shift
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 1
    ;;
  esac
  shift
done

# ── UI helpers (plain bash; gum etc. aren't installed yet) ──────────────────
if [[ -t 1 ]]; then
  B=$'\e[1m' DIM=$'\e[2m' R=$'\e[0m' PINK=$'\e[38;5;212m' GREEN=$'\e[32m' YEL=$'\e[33m' RED=$'\e[31m'
else
  B="" DIM="" R="" PINK="" GREEN="" YEL="" RED=""
fi
section() { printf '\n%s━━ %s%s\n' "$PINK$B" "$*" "$R"; }
say() { printf '   %s\n' "$*"; }
note() { printf '   %s%s%s\n' "$DIM" "$*" "$R"; }
ok() { printf '   %s✓%s %s\n' "$GREEN" "$R" "$*"; }
warn() { printf '   %s!%s %s\n' "$YEL" "$R" "$*"; }
bad() { printf '   %s✗%s %s\n' "$RED" "$R" "$*"; }
die() {
  printf '\n%s✗ %s%s\n' "$RED$B" "$*" "$R" >&2
  exit 1
}

# ask VAR "Question" "default"
ask() {
  local __var="$1" __q="$2" __def="${3:-}" __ans
  read -r -p "   $__q${__def:+ [$__def]}: " __ans || true
  printf -v "$__var" '%s' "${__ans:-$__def}"
}
# yesno "Question" y|n  → exit status 0 for yes
yesno() {
  local q="$1" def="${2:-n}" ans hint="[y/N]"
  [[ "$def" == y ]] && hint="[Y/n]"
  read -r -p "   $q $hint " ans || true
  ans="${ans:-$def}"
  [[ "${ans,,}" == y* ]]
}

git_() {
  if command -v git >/dev/null; then
    git -C "$REPO" "$@"
  else
    nix shell nixpkgs#git --command git -C "$REPO" "$@"
  fi
}

# ── Welcome ─────────────────────────────────────────────────────────────────
printf '\n%s  Halix bootstrap%s\n' "$PINK$B" "$R"
note "Repo: $REPO"
cat <<EOF

   This sets up this machine as a Halix host:
     1. checks the machine is ready (NixOS, UEFI, network, disk space)
     2. detects CPU, GPUs and whether it's a laptop
     3. asks for a host name, profile and optional features
     4. writes hosts/<name>/ (config + your installer's hardware-configuration.nix)
     5. builds the system as you, then activates it with sudo

   It does not partition disks, clone anything, or commit to git.
   Nothing is written until you confirm the summary — Ctrl-C is safe until then.
EOF

# ── 1. Preflight ────────────────────────────────────────────────────────────
section "1/5  Preflight checks"
fatal=0

if [[ -e /etc/NIXOS ]]; then ok "Running NixOS $(nixos-version 2>/dev/null || true)"; else
  bad "This isn't NixOS (no /etc/NIXOS). Install NixOS first, then run this."
  fatal=1
fi

if ((EUID == 0)); then
  bad "Don't run this as root — run it as the user who will own ~/Halix (sudo is used when needed)."
  fatal=1
else ok "Running as $USER"; fi

if command -v sudo >/dev/null; then ok "sudo available"; else
  bad "sudo not found — your user needs to be in the 'wheel' group (the installer does this for the first user)."
  fatal=1
fi

HWCONF=/etc/nixos/hardware-configuration.nix
if [[ -f "$HWCONF" ]]; then ok "Found $HWCONF"; else
  bad "$HWCONF is missing. Generate it with:  sudo nixos-generate-config"
  fatal=1
fi

if [[ -d /sys/firmware/efi ]]; then ok "Booted in UEFI mode (needed for systemd-boot)"; else
  bad "Booted in legacy BIOS mode. Halix uses systemd-boot (modules/core/boot.nix), which needs UEFI."
  note "Reinstall in UEFI mode, or set hal.boot.enable = false and configure GRUB in the host by hand."
  fatal=1
fi

if getent hosts cache.nixos.org >/dev/null 2>&1; then ok "Network: cache.nixos.org resolves"; else
  warn "Can't resolve cache.nixos.org — the build downloads a lot, so connect first (nmtui)."
fi

free_gb=$(($(df -Pk /nix | awk 'NR==2 {print $4}') / 1024 / 1024))
if ((free_gb >= 30)); then ok "Free space on /nix: ${free_gb} GB"; else
  warn "Only ${free_gb} GB free on /nix — a full desktop build wants ~30 GB."
fi

if command -v git >/dev/null; then ok "git available"; else
  note "git isn't installed yet — will use it via 'nix shell' (it's installed by the config)."
fi

((fatal)) && die "Fix the problems above and re-run scripts/bootstrap.sh"

# ── 2. Detect hardware ──────────────────────────────────────────────────────
section "2/5  This machine"

state_version="$(grep -oP 'system\.stateVersion\s*=\s*"\K[^"]+' /etc/nixos/configuration.nix 2>/dev/null || true)"
[[ -n "$state_version" ]] || state_version="$(nixos-version | cut -d. -f1-2)"
say "NixOS stateVersion: ${B}$state_version${R}  ${DIM}(from the installer; never bump this on upgrades)${R}"

cpu="$(grep -m1 -oP 'vendor_id\s*:\s*\K\S+' /proc/cpuinfo || echo unknown)"
case "$cpu" in
GenuineIntel) cpu_name="Intel" ;;
AuthenticAMD) cpu_name="AMD" ;;
*) cpu_name="$cpu" ;;
esac
say "CPU: $cpu_name"

is_laptop=0
compgen -G "/sys/class/power_supply/BAT*" >/dev/null && is_laptop=1
say "Form factor: $( ((is_laptop)) && echo "laptop (battery found)" || echo "desktop (no battery)")"

has_intel_gpu=0 has_nvidia=0 has_amd_gpu=0 intel_bus="" nvidia_bus=""
for dev in /sys/bus/pci/devices/*; do
  [[ "$(<"$dev/class")" == 0x03* ]] || continue # display controllers only
  IFS=':.' read -r _ bus slot fn <<<"${dev##*/}"
  busid="PCI:$((16#$bus)):$((16#$slot)):$((16#$fn))"
  case "$(<"$dev/vendor")" in
  0x8086)
    has_intel_gpu=1 intel_bus="$busid"
    say "GPU: Intel   $DIM$busid$R"
    ;;
  0x10de)
    has_nvidia=1 nvidia_bus="$busid"
    say "GPU: NVIDIA  $DIM$busid$R"
    ;;
  0x1002)
    has_amd_gpu=1
    say "GPU: AMD     $DIM$busid$R"
    ;;
  *) say "GPU: other ($(<"$dev/vendor"))  $DIM$busid$R" ;;
  esac
done

say "Current hostname: $(hostname)"

# ── 3. Questions ────────────────────────────────────────────────────────────
section "3/5  Host setup"

existing_hosts="$(find "$REPO/hosts" -mindepth 1 -maxdepth 1 -type d -printf '%f ' | sed 's/ $//')"
note "Existing hosts: $existing_hosts"

default_host="$(hostname)"
[[ "$default_host" == nixos || "$default_host" == localhost ]] && default_host=""
host="$HOST_ARG"
while true; do
  [[ -n "$host" ]] || ask host "Host name for this machine" "$default_host"
  if [[ "$host" =~ ^[a-z0-9][a-z0-9-]{0,62}$ ]]; then break; fi
  warn "Use lowercase letters, digits and dashes (e.g. halix-desktop)."
  host=""
done
HOST_DIR="$REPO/hosts/$host"

GENERATE=1
if [[ -e "$HOST_DIR" ]]; then
  warn "hosts/$host already exists."
  if yesno "Skip generating and just build/switch to the existing hosts/$host?" y; then
    GENERATE=0
  else
    die "Pick a different name, or remove hosts/$host first."
  fi
fi

features=()
extra_nix=""
sway_outputs=() # "name width height scale", filled when sway is chosen
username="" profile="" prime=0 intel_va=0
if ((GENERATE)); then
  echo
  ask username "Primary user (hal.user.name)" "$USER"
  if ! getent passwd "$username" >/dev/null; then
    warn "User '$username' doesn't exist yet; it will be created without a password."
    note "Set one after the switch with:  sudo passwd $username"
  fi

  echo
  def_profile=desktop
  ((is_laptop)) && def_profile=laptop
  note "desktop = GUI baseline (Wayland, fonts, ly, Firefox, dev tools, Syncthing, Mullvad, terminal)"
  note "laptop  = desktop + power-profiles-daemon, thermald, redistributable firmware"
  while true; do
    ask profile "Profile (desktop/laptop)" "$def_profile"
    [[ "$profile" == desktop || "$profile" == laptop ]] && break
  done

  echo
  note "Optional features:"
  note "Sway's config is managed in Nix (modules/desktop/sway/config.nix), not in dotfiles."
  yesno "Sway + Noctalia shell (tiling session; pick \"Sway\" at the ly login)?" y && features+=("sway")
  yesno "Docker (adds $username to the docker group)?" n && features+=("docker")
  yesno "Steam?" n && features+=("steam")
  if yesno "Ollama + Open WebUI (local LLMs)?" n; then
    features+=("ollama")
    if ((has_nvidia)); then
      warn "With NVIDIA this uses ollama-cuda. The CUDA binary cache is only configured after the"
      note "first switch, so on this first build it may compile from source (hours). Consider enabling"
      note "it later instead: say no now, then set hal.ollama.enable = true and run 'halix update'."
      yesno "Enable Ollama anyway?" n || unset 'features[-1]'
    fi
  fi

  if ((has_nvidia && has_intel_gpu)); then
    echo
    note "Intel + NVIDIA detected: hybrid graphics. hal.nvidiaPrime sets up the proprietary"
    note "driver with PRIME offload (run GPU apps with 'nvidia-offload <app>')."
    yesno "Enable NVIDIA PRIME offload (Intel $intel_bus, NVIDIA $nvidia_bus)?" y && prime=1
  elif ((has_nvidia)); then
    warn "NVIDIA GPU without an Intel iGPU: hal.nvidiaPrime doesn't fit. Add hardware.nvidia settings"
    note "to hosts/$host/configuration.nix by hand after setup."
  fi
  if ((has_amd_gpu && has_nvidia)); then
    note "AMD + NVIDIA hybrid isn't covered by hal.nvidiaPrime (it expects intelBusId)."
  fi

  if ((has_intel_gpu)); then
    yesno "Add Intel VA-API video acceleration (intel-media-driver, vpl-gpu-rt)?" y && intel_va=1
  fi

  # Monitors for sway + the Noctalia bar (hal.outputs), from connected DRM connectors.
  # Connector names (eDP-1, DP-2, HDMI-A-1) match what sway calls them.
  if [[ " ${features[*]} " == *" sway "* ]]; then
    echo
    note "Detecting connected monitors for hal.outputs (refresh rate is left to sway):"
    conns=()
    for c in /sys/class/drm/card*-eDP-* /sys/class/drm/card*-*; do # laptop panel first
      [[ -e "$c/status" && "$(<"$c/status")" == connected ]] || continue
      [[ " ${conns[*]} " == *" $c "* ]] || conns+=("$c")
    done
    for c in "${conns[@]}"; do
      name="${c##*/}"
      name="${name#card*-}"
      mode="$(head -n1 "$c/modes" 2>/dev/null || true)"
      [[ "$mode" =~ ^([0-9]+)x([0-9]+) ]] || continue
      w="${BASH_REMATCH[1]}" h="${BASH_REMATCH[2]}"
      def_scale=1.0
      if [[ "$name" == eDP-* ]] && ((w >= 2880)); then
        def_scale=2.0
      elif [[ "$name" == eDP-* ]] && ((w >= 2160)); then
        def_scale=1.5
      fi
      while true; do
        ask scale "Scale for $name (${w}x${h})" "$def_scale"
        [[ "$scale" =~ ^[0-9]+(\.[0-9]+)?$ ]] && break
        warn "Enter a number like 1.0, 1.5 or 2.0."
      done
      [[ "$scale" == *.* ]] || scale="$scale.0"
      sway_outputs+=("$name $w $h $scale")
    done
    ((${#sway_outputs[@]})) || note "No connected monitors found; sway will auto-configure (set hal.outputs later)."
  fi

  # Build the extra Nix lines
  [[ "$username" != hal ]] && extra_nix+="    user.name = \"$username\";"$'\n'
  [[ "$REPO" != "/home/$username/Halix" ]] && extra_nix+="    halixCli.flakePath = \"$REPO\";"$'\n'
  for f in "${features[@]}"; do
    [[ "$f" == sway ]] && continue
    extra_nix+="    $f.enable = true;"$'\n'
  done
  if [[ " ${features[*]} " == *" sway "* ]]; then
    extra_nix+=$'\n'"    # Tiling session with the Noctalia shell; pick \"Sway\" in ly."$'\n'
    extra_nix+="    # Config: modules/desktop/sway/config.nix (~/.config/sway/config is ignored)."$'\n'
    extra_nix+="    sway.enable = true;"$'\n'
    if ((${#sway_outputs[@]})); then
      extra_nix+=$'\n'"    # Monitors left to right, shared by sway and the Noctalia bar (detected by"$'\n'
      extra_nix+="    # bootstrap.sh). Change \`scale\` to adjust UI size. Names: swaymsg -t get_outputs"$'\n'
      extra_nix+="    outputs = ["$'\n'
      for o in "${sway_outputs[@]}"; do
        read -r oname ow oh oscale <<<"$o"
        extra_nix+="      {"$'\n'"        name = \"$oname\";"$'\n'"        width = $ow;"$'\n'
        extra_nix+="        height = $oh;"$'\n'"        scale = $oscale;"$'\n'"      }"$'\n'
      done
      extra_nix+="    ];"$'\n'
    fi
  fi
  if ((prime)); then
    extra_nix+=$'\n'"    # Hybrid graphics: bus IDs detected by bootstrap.sh"$'\n'
    extra_nix+="    nvidiaPrime = {"$'\n'"      enable = true;"$'\n'
    extra_nix+="      intelBusId = \"$intel_bus\";"$'\n'"      nvidiaBusId = \"$nvidia_bus\";"$'\n'"    };"$'\n'
  fi
fi

# ── 4. Summary ──────────────────────────────────────────────────────────────
section "4/5  Summary"
say "Host:     ${B}$host${R}  ${DIM}→ nixosConfigurations.$host${R}"
if ((GENERATE)); then
  say "User:     $username"
  say "Profile:  $profile"
  say "Features: ${features[*]:-none}$( ((prime)) && echo " nvidiaPrime")$( ((intel_va)) && echo " intel-vaapi")"
  for o in "${sway_outputs[@]}"; do
    read -r oname ow oh oscale <<<"$o"
    say "Monitor:  $oname ${ow}x${oh} @ scale $oscale"
  done
  say "Writes:   hosts/$host/configuration.nix, hosts/$host/hardware-configuration.nix"
fi
if ((DRY)); then say "Then:     build only (dry run)"; else say "Then:     build as $USER, activate with sudo, make it the boot default"; fi
note "The first build downloads several GB; expect 10–60 minutes."
echo
yesno "Go ahead?" y || die "Cancelled — nothing was written."

# ── 5. Generate, build, switch ──────────────────────────────────────────────
section "5/5  Generate & build"

if ((GENERATE)); then
  mkdir -p "$HOST_DIR"
  cp "$HWCONF" "$HOST_DIR/hardware-configuration.nix"
  ok "Copied hardware-configuration.nix"

  args="{...}"
  ((intel_va)) && args="{pkgs, ...}"
  {
    printf '# Generated by scripts/bootstrap.sh on %s. Edit freely.\n' "$(date +%F)"
    printf '# All feature toggles: grep -rh "options.hal" modules/  (run from the repo root)\n'
    printf '%s: {\n' "$args"
    printf '  imports = [\n    ./hardware-configuration.nix\n    ../../profiles/%s.nix\n  ];\n\n' "$profile"
    printf '  networking.hostName = "%s";\n\n' "$host"
    printf '  # Features on top of the %s profile\n  hal = {\n' "$profile"
    if [[ -n "$extra_nix" ]]; then printf '%s' "$extra_nix"; else printf '    # e.g. docker.enable = true;\n'; fi
    printf '  };\n\n'
    printf '  # Dotfiles: stow packages from ~/Dotfiles-halix into ~/\n'
    printf '  hal.dotfiles.stowPackages = [];\n\n'
    printf '  # Release this machine was first installed with. Do not change it on upgrades.\n'
    printf '  system.stateVersion = "%s";\n' "$state_version"
    if ((intel_va)); then
      printf '\n  # Intel Hardware Acceleration (VA-API / QuickSync)\n'
      printf '  hardware.graphics = {\n    enable = true;\n    enable32Bit = true;\n'
      printf '    extraPackages = with pkgs; [\n      intel-media-driver\n      vpl-gpu-rt\n    ];\n  };\n'
    fi
    printf '}\n'
  } >"$HOST_DIR/configuration.nix"
  ok "Wrote hosts/$host/configuration.nix"
fi

# Flakes only see files git knows about.
git_ add "hosts/$host"
ok "Staged hosts/$host (flakes ignore untracked files)"

OUT="${XDG_CACHE_HOME:-$HOME/.cache}/halix/result"
mkdir -p "$(dirname "$OUT")"
say "Building nixosConfigurations.$host ..."
if ! nix build "$REPO#nixosConfigurations.$host.config.system.build.toplevel" --out-link "$OUT"; then
  die "Build failed. Fix hosts/$host/configuration.nix and re-run (it will reuse the host)."
fi
NEW="$(readlink -f "$OUT")"
ok "Built $NEW"

if ((DRY)); then
  ok "Dry run — not switching. Run without --dry-run to activate."
  exit 0
fi

say "Activating (sudo)..."
sudo nix-env --profile /nix/var/nix/profiles/system --set "$NEW"
if ! sudo "$NEW/bin/switch-to-configuration" switch; then
  warn "Activation reported errors (often just a service that failed to restart)."
  note "It is still the boot default; check 'systemctl --failed' after rebooting."
fi
ok "Switched — $host is now the boot default"

# ── Next steps ──────────────────────────────────────────────────────────────
printf '\n%s✓ %s is set up%s\n' "$GREEN$B" "$host" "$R"
cat <<EOF

   Next steps
     1. ${B}Reboot${R} — picks up the new hostname, display manager and drivers.
EOF
if ((GENERATE)) && ! getent passwd "$username" >/dev/null 2>&1; then
  printf '     •  Set a password for %s first:  sudo passwd %s\n' "$username" "$username"
fi
cat <<EOF
     2. Open a new shell and commit the new host:  ${B}halix update${R}
        (it formats, shows the diff, rebuilds — nothing to activate — and commits)
     3. Tweak hosts/$host/configuration.nix any time, then ${B}halix update${R} again.

   Day-to-day
     halix update    rebuild & switch from the current tree   (alias: update)
     halix upgrade   bump flake inputs, rebuild & switch       (alias: upgrade)
     halix clean     prune old generations & GC                (alias: cleanup)
     ${DIM}A weekly nh clean timer also runs automatically.${R}

   Sway users: pick "Sway" at the ly login. The config is Nix, not dotfiles —
   edit modules/desktop/sway/config.nix (monitors: hal.outputs in the host), then
   ${B}halix update${R}. ~/.config/sway/config is ignored.
EOF
