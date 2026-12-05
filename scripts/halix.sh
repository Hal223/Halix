#!/usr/bin/env bash
# halix — day-to-day management of the Halix NixOS flake.
#
#   halix update    format → review → build → package diff → switch → commit
#   halix upgrade   same, but first bumps flake.lock (nix flake update)
#   halix clean     delete old generations + garbage-collect (via nh)
#
# Installed system-wide by modules/programs/halix-cli.nix (hal.halixCli.enable);
# can also be run straight from the repo: ./scripts/halix.sh update
set -euo pipefail

FLAKE_DIR="${FLAKE_DIR:-${NH_FLAKE:-$HOME/Halix}}"
HOST="${HALIX_HOST:-$(hostname)}"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/halix"
RESULT="$CACHE_DIR/result" # GC root for the last build
KEEP_SINCE="${HALIX_KEEP_SINCE:-30d}"
KEEP_MIN="${HALIX_KEEP_MIN:-5}"

# ── Bootstrap dependencies ──────────────────────────────────────────────────
# Present when installed via the Nix module; when run from the repo on a
# machine that doesn't have them yet, re-exec inside a temporary nix shell.
missing=()
for bin in gum nh alejandra git; do command -v "$bin" >/dev/null || missing+=("$bin"); done
if ((${#missing[@]})); then
  if [[ -z "${HALIX_BOOTSTRAPPED:-}" ]]; then
    echo "Missing: ${missing[*]} — re-running inside a temporary nix shell..."
    export HALIX_BOOTSTRAPPED=1
    exec nix --extra-experimental-features "nix-command flakes" shell \
      nixpkgs#gum nixpkgs#nh nixpkgs#alejandra nixpkgs#git \
      --command bash "$(realpath "$0")" "$@"
  fi
  echo "error: still missing ${missing[*]}" >&2
  exit 1
fi

# ── Options ─────────────────────────────────────────────────────────────────
usage() {
  cat <<EOF
Usage: halix <command> [options]

Commands:
  update             Format, review, build and switch the current tree
  upgrade            Update flake inputs (flake.lock), then do an update
  clean              Remove generations older than $KEEP_SINCE (keeping at least $KEEP_MIN) and GC

Options (update / upgrade):
  -y, --yes          Don't prompt; accept all defaults
  -n, --dry-run      Build and show the package diff only (no switch, no commit)
  -m, --message MSG  Note appended to the commit message
      --host NAME    Build nixosConfigurations.NAME instead of \$(hostname)
  -h, --help         Show this help

Environment: FLAKE_DIR / NH_FLAKE (repo, default ~/Halix), HALIX_HOST,
             HALIX_KEEP_SINCE (default 30d), HALIX_KEEP_MIN (default 5)
EOF
}

CMD="${1:-}"
case "$CMD" in
update | upgrade | clean) shift ;;
-h | --help | help)
  usage
  exit 0
  ;;
*)
  usage >&2
  exit 1
  ;;
esac

YES=0
DRY=0
NOTE=""
while (($#)); do
  case "$1" in
  -y | --yes) YES=1 ;;
  -n | --dry-run) DRY=1 ;;
  -m | --message)
    NOTE="${2:?--message needs a value}"
    shift
    ;;
  --host)
    HOST="${2:?--host needs a value}"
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

# ── UI helpers ──────────────────────────────────────────────────────────────
ACCENT=212 MUTED=245 GOOD=42 WARN=214 BAD=196
STEP=0 TOTAL=5
LOCK_BACKUP=""

step() {
  STEP=$((STEP + 1))
  echo
  gum style --foreground "$ACCENT" --bold "━━ [$STEP/$TOTAL] $*"
}
info() { gum style --foreground "$MUTED" "   $*"; }
ok() { gum style --foreground "$GOOD" "   ✓ $*"; }
warn() { gum style --foreground "$WARN" "   ! $*"; }
fail() { gum style --foreground "$BAD" --bold "   ✗ $*"; }
indent() { sed 's/^/   /'; }
confirm() { ((YES)) || gum confirm "$@"; }
elapsed() { printf '%dm%02ds' $((SECONDS / 60)) $((SECONDS % 60)); }
banner() {
  gum style --border rounded --border-foreground "$ACCENT" --padding "0 2" --margin "1 0 0 0" \
    "$(gum style --bold --foreground "$ACCENT" "  $1")" \
    "$(gum style --foreground "$MUTED" "$2")"
}

current_gen() {
  basename "$(readlink /nix/var/nix/profiles/system)" | sed -E 's/^system-([0-9]+)-link$/\1/'
}

# Offer to put flake.lock back if an upgrade doesn't make it to a switch.
restore_lock() {
  [[ -n "$LOCK_BACKUP" && -f "$LOCK_BACKUP" ]] || return 0
  if ((YES)) || gum confirm "Revert flake.lock to its pre-upgrade state?"; then
    cp "$LOCK_BACKUP" flake.lock
    git add flake.lock
    ok "flake.lock restored"
  else
    info "Keeping the updated flake.lock (staged)"
  fi
  LOCK_BACKUP=""
}

die() {
  fail "$*"
  restore_lock
  info "Stopped after $(elapsed). Your changes are still staged."
  exit 1
}
trap 'echo; die "Interrupted"' INT

if ((EUID == 0)); then
  echo "error: run halix as your normal user; it uses sudo only for activation." >&2
  exit 1
fi

cd "$FLAKE_DIR"
mkdir -p "$CACHE_DIR"

# ── clean ───────────────────────────────────────────────────────────────────
if [[ "$CMD" == clean ]]; then
  banner "Halix clean" "keep generations newer than $KEEP_SINCE · keep at least $KEEP_MIN"
  nh clean all --keep-since "$KEEP_SINCE" --keep "$KEEP_MIN" --ask
  # Drop deleted generations from the boot menu without rebuilding anything.
  info "Refreshing boot entries..."
  sudo /run/current-system/bin/switch-to-configuration boot >/dev/null
  ok "Boot menu updated"
  exit 0
fi

# ── update / upgrade ────────────────────────────────────────────────────────
if [[ ! -f "hosts/$HOST/configuration.nix" ]]; then
  echo "error: no nixosConfigurations.$HOST in $FLAKE_DIR (hosts/$HOST/ missing?)." >&2
  echo "       Pass --host NAME, or run scripts/bootstrap.sh to add this machine." >&2
  exit 1
fi

OLD_GEN="$(current_gen)"
[[ "$CMD" == upgrade ]] && TOTAL=6
title="Halix $CMD"
banner "$title" "host $HOST · branch $(git branch --show-current) · gen $OLD_GEN$( ((DRY)) && echo ' · dry-run')"

# Upgrade: bump flake inputs ─────────────────────────────────────────────────
if [[ "$CMD" == upgrade ]]; then
  step "Update flake inputs"
  LOCK_BACKUP="$CACHE_DIR/flake.lock.pre-upgrade"
  cp flake.lock "$LOCK_BACKUP"
  if ! upd_out="$(nix flake update 2>&1)"; then
    echo "$upd_out" | indent
    die "nix flake update failed"
  fi
  if cmp -s flake.lock "$LOCK_BACKUP"; then
    ok "All inputs already up to date"
    LOCK_BACKUP=""
  else
    # nix prints "• Updated input 'x':" followed by old/new revision lines
    echo "$upd_out" | grep -E "Updated input|→|'github:|'git\+" | indent || true
    ok "flake.lock updated"
  fi
fi

# Format & stage ─────────────────────────────────────────────────────────────
step "Format & stage"
if ! fmt_out="$(alejandra -q . 2>&1)"; then
  echo "$fmt_out" | indent
  die "alejandra failed (syntax error?)"
fi
ok "Formatted with alejandra"
git add -A
ok "Staged all changes"

# Review changes ─────────────────────────────────────────────────────────────
step "Review changes"
if git diff --staged --quiet; then
  info "No uncommitted changes — rebuilding the current tree."
else
  git -c color.ui=always diff --staged --compact-summary | indent
  if ((!YES)); then
    while true; do
      choice="$(gum choose --header "What next?" "Build" "View full diff" "Abort")" || choice="Abort"
      case "$choice" in
      "View full diff") git -c color.ui=always diff --staged | less -R ;;
      "Abort") die "Aborted by user" ;;
      *) break ;;
      esac
    done
  fi
fi

# Build (nh: nom progress + package diff against the running system) ─────────
step "Build $HOST"
if ! nh os build "$FLAKE_DIR" --hostname "$HOST" --out-link "$RESULT" --diff always; then
  die "Build failed — see errors above"
fi
NEW="$(readlink -f "$RESULT")"
ok "Built $(basename "$NEW")"

# Switch ─────────────────────────────────────────────────────────────────────
step "Switch"
if ((DRY)); then
  info "Dry run — skipping switch. Build kept at $RESULT"
  restore_lock
elif [[ "$NEW" == "$(readlink -f /run/current-system)" ]]; then
  ok "Identical to the running system — nothing to activate"
else
  confirm "Switch to the new generation?" || die "Switch cancelled"
  # Activate the store path we just built; nh handles sudo and skips re-evaluation.
  if ! nh os switch "$NEW" --diff never; then
    die "Switch failed — see activation output above"
  fi
  ok "Switched to generation $(current_gen)"
fi
LOCK_BACKUP=""

# Commit ─────────────────────────────────────────────────────────────────────
step "Commit"
if ((DRY)); then
  info "Dry run — leaving changes staged"
elif git diff --staged --quiet; then
  info "Nothing to commit"
else
  if [[ -z "$NOTE" && $YES -eq 0 ]]; then
    NOTE="$(gum input --placeholder "Optional note for the commit (Enter to skip)" --width 60)" || true
  fi
  kind="Build"
  [[ "$CMD" == upgrade ]] && kind="Upgrade"
  subject="$kind: gen $(current_gen) ($HOST)${NOTE:+ - $NOTE}"
  git commit -q -m "$subject" -m "$NEW"
  ok "$subject"
fi

# ── Summary ─────────────────────────────────────────────────────────────────
echo
gum style --border rounded --border-foreground "$GOOD" --padding "0 2" \
  "$(gum style --bold --foreground "$GOOD" "✓ Done in $(elapsed)")" \
  "$(gum style --foreground "$MUTED" "generation $OLD_GEN → $(current_gen)")"
