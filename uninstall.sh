#!/usr/bin/env bash
set -euo pipefail

INSTALL_DIR="${SUNRISE_DIR:-$HOME/sunrise}"
YES=0
DRY_RUN=0
KEEP_DATA=0

usage() {
  cat <<'EOF'
Usage: uninstall.sh [options]

Cleanly stops and removes a Sunrise SMP installation.

Options:
  --dir <path>    Installation directory (default: ~/sunrise)
  --keep-data     Keep world and plugin data under <dir>/data
  --yes, -y       Skip confirmation prompt
  --dry-run       Show what would be removed without deleting anything
  -h, --help      Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir)
      [[ $# -ge 2 ]] || { echo "error: --dir requires a path" >&2; exit 2; }
      INSTALL_DIR="$2"
      shift 2
      ;;
    --keep-data)
      KEEP_DATA=1
      shift
      ;;
    --yes|-y)
      YES=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown option '$1'" >&2
      usage >&2
      exit 2
      ;;
  esac
done

# Safety guard: never allow deleting root, $HOME, or empty paths.
RESOLVED_DIR="$(realpath -m "$INSTALL_DIR")"
RESOLVED_HOME="$(realpath -m "$HOME")"
if [[ -z "$RESOLVED_DIR" || "$RESOLVED_DIR" == "/" || "$RESOLVED_DIR" == "$RESOLVED_HOME" ]]; then
  echo "error: refusing to uninstall unsafe path '$RESOLVED_DIR'" >&2
  exit 1
fi

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

if [[ ! -d "$RESOLVED_DIR" ]]; then
  echo "Nothing to uninstall: '$RESOLVED_DIR' does not exist."
  exit 0
fi

if [[ "$YES" -eq 0 ]]; then
  if [[ "$KEEP_DATA" -eq 1 ]]; then
    echo "This will stop Sunrise services and remove '$RESOLVED_DIR' (keeping '$RESOLVED_DIR/data')."
  else
    echo "This will stop Sunrise services and permanently delete '$RESOLVED_DIR' (including world/plugin data)."
  fi
  read -r -p "Continue? [y/N] " reply </dev/tty || reply=""
  case "$reply" in
    [yY]|[yY][eE][sS]) ;;
    *)
      echo "Aborted."
      exit 0
      ;;
  esac
fi

# Stop systemd services if installed (user or system).
if command -v systemctl >/dev/null 2>&1; then
  for unit in sunrise-server.service sunrise-panel.service; do
    if systemctl --user list-unit-files "$unit" >/dev/null 2>&1 && systemctl --user list-unit-files "$unit" | grep -q "$unit"; then
      run_cmd systemctl --user disable --now "$unit" || true
      run_cmd rm -f "$HOME/.config/systemd/user/$unit"
    fi
  done
  if [[ -d "$HOME/.config/systemd/user" ]]; then
    run_cmd systemctl --user daemon-reload || true
  fi
fi

# Stop Docker Compose stack if present.
if [[ -f "$RESOLVED_DIR/docker-compose.yml" ]] && command -v docker >/dev/null 2>&1; then
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] (cd '$RESOLVED_DIR' && docker compose down)"
  else
    (cd "$RESOLVED_DIR" && docker compose down >/dev/null 2>&1 || true)
  fi
fi

# Remove files.
if [[ "$KEEP_DATA" -eq 1 ]]; then
  shopt -s dotglob nullglob
  for entry in "$RESOLVED_DIR"/*; do
    base="$(basename "$entry")"
    [[ "$base" == "data" ]] && continue
    run_cmd rm -rf "$entry"
  done
  shopt -u dotglob nullglob
  echo "Sunrise SMP uninstalled from '$RESOLVED_DIR' (data/ preserved)."
else
  run_cmd rm -rf "$RESOLVED_DIR"
  echo "Sunrise SMP uninstalled from '$RESOLVED_DIR'."
fi
