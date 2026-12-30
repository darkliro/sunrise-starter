#!/usr/bin/env bash
# Sunrise Starter one-line installer.
# Works with: curl -fsSL https://raw.githubusercontent.com/darkliro/sunrise-starter/main/install.sh | bash
# and locally via: ./install.sh
set -euo pipefail

REPO_URL="${SUNRISE_STARTER_URL:-https://github.com/darkliro/sunrise-starter.git}"
YES=0
DRY_RUN=0
PROFILE=""
ACCESS=""
INSTALL_DIR=""
PANEL_PORT="${SUNRISE_PANEL_PORT:-8080}"

usage() {
  cat <<'EOF'
Usage: install.sh [options]

Install a Sunrise SMP server and web panel in one step.

Options:
  --yes, -y                     Non-interactive mode (smart defaults: smp-core, local)
  --dry-run                     Validate and print planned actions without writing/downloading
  --profile NAME                minimal | smp-core | full-43 (default: smp-core)
  --access MODE                 local | playit | tailscale (default: local)
  --dir DIR                     Server install directory (default: /srv/sunrise when writable, else $HOME/sunrise)
  --panel-port PORT             Local panel port (default: 8080)
  -h, --help                    Show this help

Interactive mode asks only two questions:
  1) Profile: smp-core (recommended), minimal, or full-43
  2) Access: Local / LAN, Public free (playit.gg), or Private (Tailscale)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --yes|-y)
      YES=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --profile)
      [[ $# -ge 2 ]] || { echo "error: --profile requires a value" >&2; exit 2; }
      PROFILE="$2"
      shift 2
      ;;
    --access)
      [[ $# -ge 2 ]] || { echo "error: --access requires a value" >&2; exit 2; }
      ACCESS="$2"
      shift 2
      ;;
    --dir)
      [[ $# -ge 2 ]] || { echo "error: --dir requires a value" >&2; exit 2; }
      INSTALL_DIR="$2"
      shift 2
      ;;
    --panel-port)
      [[ $# -ge 2 ]] || { echo "error: --panel-port requires a value" >&2; exit 2; }
      PANEL_PORT="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ -n "$PROFILE" ]]; then
  case "$PROFILE" in
    minimal|smp-core|full-43) ;;
    *) echo "error: --profile must be minimal, smp-core or full-43" >&2; exit 2 ;;
  esac
fi
if [[ -n "$ACCESS" ]]; then
  case "$ACCESS" in
    local|playit|tailscale) ;;
    *) echo "error: --access must be local, playit or tailscale" >&2; exit 2 ;;
  esac
fi
case "$PANEL_PORT" in
  ""|*[!0-9]*) echo "error: --panel-port must be a number" >&2; exit 2 ;;
esac
if (( PANEL_PORT < 1 || PANEL_PORT > 65535 )); then
  echo "error: --panel-port must be between 1 and 65535" >&2
  exit 2
fi

if [[ -z "$INSTALL_DIR" ]]; then
  if [[ "$(id -u)" -eq 0 ]] || [[ -w /srv ]]; then
    INSTALL_DIR="/srv/sunrise"
  else
    INSTALL_DIR="$HOME/sunrise"
  fi
fi

have_tty() {
  if [[ -t 0 ]]; then
    return 0
  fi
  ( : </dev/tty ) 2>/dev/null
}

ask() {
  local prompt="$1"
  local __answer=""
  if [[ -t 0 ]]; then
    read -r -p "$prompt" __answer || true
  else
    read -r -p "$prompt" __answer </dev/tty || true
  fi
  printf '%s' "$__answer"
}

if [[ "$YES" -eq 0 ]] && have_tty; then
  if [[ -z "$PROFILE" ]]; then
    echo
    echo "Profile:"
    echo "  1) smp-core (12 plugins, recommended)"
    echo "  2) minimal (6)"
    echo "  3) full-43 (43)"
    answer="$(ask 'Choose profile [1]: ')"
    case "${answer:-1}" in
      1|smp-core|"") PROFILE="smp-core" ;;
      2|minimal) PROFILE="minimal" ;;
      3|full-43) PROFILE="full-43" ;;
      *) echo "error: invalid profile choice: $answer" >&2; exit 2 ;;
    esac
  fi
  if [[ -z "$ACCESS" ]]; then
    echo
    echo "Access:"
    echo "  1) Local / LAN"
    echo "  2) Public free (playit.gg)"
    echo "  3) Private (Tailscale)"
    answer="$(ask 'Choose access [1]: ')"
    case "${answer:-1}" in
      1|local|"") ACCESS="local" ;;
      2|playit|playit.gg) ACCESS="playit" ;;
      3|tailscale) ACCESS="tailscale" ;;
      *) echo "error: invalid access choice: $answer" >&2; exit 2 ;;
    esac
  fi
else
  PROFILE="${PROFILE:-smp-core}"
  ACCESS="${ACCESS:-local}"
fi

SCRIPT_PATH="${BASH_SOURCE[0]:-}"
LOCAL_REPO=""
if [[ -n "$SCRIPT_PATH" && -f "$SCRIPT_PATH" ]]; then
  LOCAL_REPO="$(cd "$(dirname "$SCRIPT_PATH")" && pwd -P)"
fi

REPO_ROOT=""
if [[ -n "$LOCAL_REPO" && -f "$LOCAL_REPO/scripts/quickstart.sh" ]]; then
  REPO_ROOT="$LOCAL_REPO"
fi

if [[ -z "$REPO_ROOT" ]]; then
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "==> Sunrise one-line installer (dry-run)"
    echo "profile: $PROFILE"
    echo "access: $ACCESS"
    echo "dir: $INSTALL_DIR"
    echo "panel port: $PANEL_PORT"
    echo "dry-run: would clone $REPO_URL and run scripts/quickstart.sh --profile $PROFILE --dir $INSTALL_DIR --no-start --panel-port $PANEL_PORT"
    echo "dry-run: would download prebuilt sunrise-server/sunrise-panel from ${SUNRISE_RELEASE_URL:-https://github.com/darkliro/sunrise-starter/releases/latest/download} into $INSTALL_DIR/bin (SHA-256 verified against SHA256SUMS.txt when available)"
    if [[ "$ACCESS" != "local" ]]; then
      echo "dry-run: would run scripts/setup-remote.sh $ACCESS --panel-port $PANEL_PORT"
    fi
    echo "dry-run: no files were changed"
    exit 0
  fi

  command -v git >/dev/null 2>&1 || { echo "error: git is required to fetch sunrise-starter" >&2; exit 127; }
  CACHE_DIR="${SUNRISE_STARTER_DIR:-$HOME/.cache/sunrise-starter}"
  if [[ -d "$CACHE_DIR/.git" ]]; then
    echo "==> Reusing sunrise-starter checkout in $CACHE_DIR"
    git -C "$CACHE_DIR" fetch --depth 1 origin main
    git -C "$CACHE_DIR" reset --hard origin/main
  else
    echo "==> Cloning sunrise-starter into $CACHE_DIR"
    mkdir -p "$(dirname "$CACHE_DIR")"
    git clone --depth 1 "$REPO_URL" "$CACHE_DIR"
  fi
  REPO_ROOT="$CACHE_DIR"
fi

QUICK_ARGS=(--profile "$PROFILE" --dir "$INSTALL_DIR" --no-start --remote none --panel-port "$PANEL_PORT")
if [[ "$DRY_RUN" -eq 1 ]]; then
  QUICK_ARGS+=(--dry-run)
fi

echo "==> Preparing Sunrise ($PROFILE, $ACCESS)"
bash "$REPO_ROOT/scripts/quickstart.sh" "${QUICK_ARGS[@]}"

if [[ "$ACCESS" != "local" ]]; then
  bash "$REPO_ROOT/scripts/setup-remote.sh" "$ACCESS" --panel-port "$PANEL_PORT" || true
fi

echo
echo "+--------------------------------------------------------------------+"
echo "|  Sunrise SMP is ready!                                             |"
echo "|                                                                    |"
printf '|  %-66s|\n' "Minecraft server: localhost:25565"
printf '|  %-66s|\n' "Web Panel: http://localhost:$PANEL_PORT"
printf '|  %-66s|\n' "Install dir: $INSTALL_DIR"
echo "+--------------------------------------------------------------------+"
echo

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "dry-run: no files were changed"
  exit 0
fi

if [[ -x "$INSTALL_DIR/start-sunrise.sh" ]] && { [[ -x "$INSTALL_DIR/bin/sunrise-server" ]] || command -v sunrise-server >/dev/null 2>&1; }; then
  echo "==> Starting sunrise-server and sunrise-panel"
  exec "$INSTALL_DIR/start-sunrise.sh"
fi

echo "sunrise-server binary not found yet (prebuilt release download unavailable)."
echo "Build it with 'docker compose build' or place sunrise-server and sunrise-panel in $INSTALL_DIR/bin, then run:"
echo "  $INSTALL_DIR/start-sunrise.sh"
