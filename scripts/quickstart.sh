#!/usr/bin/env bash
# One-click bare-metal / NUC quickstart: prepare profile, plugins, panel config, and start services.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"

INSTALL_DIR="${SUNRISE_DIR:-/srv/sunrise}"
PROFILE="${SUNRISE_PROFILE:-smp-core}"
REMOTE="${SUNRISE_REMOTE:-none}"
PANEL_PORT="${SUNRISE_PANEL_PORT:-8130}"
PAPER_DIR=""
INSTALL_MODS=1
START=1
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: scripts/quickstart.sh [options]

Prepare and start a 1-click Sunrise SMP server + sunrise-panel.

Options:
  --dir DIR             Install directory (default: $SUNRISE_DIR or /srv/sunrise)
  --profile NAME        minimal | smp-core | full-43 (default: $SUNRISE_PROFILE or smp-core)
  --remote MODE         tailscale | playit | cloudflare | none (default: $SUNRISE_REMOTE or none)
  --panel-port PORT     Local panel port (default: $SUNRISE_PANEL_PORT or 8130)
  --paper DIR           Optional: migrate this Paper directory into <dir>/data first
  --no-install-mods     Skip downloading .smod files (manifest still generated)
  --no-start            Prepare files only; do not launch server/panel
  --dry-run             Validate and print planned actions without writing/downloading
  -h, --help            Show this help

Binaries:
  sunrise-server and sunrise-panel are resolved from SUNRISE_SERVER_BIN,
  SUNRISE_PANEL_BIN, <dir>/bin, or PATH. If missing, quickstart downloads the
  prebuilt Linux binaries from the latest sunrise-starter GitHub Release into
  <dir>/bin (SHA-256 verified against SHA256SUMS.txt when available). Without
  a release or network, quickstart still prepares the tree and a later launch.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir|--install-dir)
      [[ $# -ge 2 ]] || { echo "error: $1 requires a directory" >&2; exit 2; }
      INSTALL_DIR="$2"
      shift 2
      ;;
    --profile)
      [[ $# -ge 2 ]] || { echo "error: --profile requires a value" >&2; exit 2; }
      PROFILE="$2"
      shift 2
      ;;
    --remote)
      [[ $# -ge 2 ]] || { echo "error: --remote requires a mode" >&2; exit 2; }
      REMOTE="$2"
      shift 2
      ;;
    --panel-port)
      [[ $# -ge 2 ]] || { echo "error: --panel-port requires a value" >&2; exit 2; }
      PANEL_PORT="$2"
      shift 2
      ;;
    --paper)
      [[ $# -ge 2 ]] || { echo "error: --paper requires a directory" >&2; exit 2; }
      PAPER_DIR="$2"
      shift 2
      ;;
    --no-install-mods)
      INSTALL_MODS=0
      shift
      ;;
    --no-start)
      START=0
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
      echo "error: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$REMOTE" in
  tailscale|playit|cloudflare|none) ;;
  *) echo "error: --remote must be tailscale, playit, cloudflare or none" >&2; exit 2 ;;
esac
case "$PANEL_PORT" in
  ""|*[!0-9]*) echo "error: --panel-port must be a number" >&2; exit 2 ;;
esac
if (( PANEL_PORT < 1 || PANEL_PORT > 65535 )); then
  echo "error: --panel-port must be between 1 and 65535" >&2
  exit 2
fi
case "$INSTALL_DIR" in
  ""|"/") echo "error: refusing unsafe --dir: $INSTALL_DIR" >&2; exit 2 ;;
esac
if [[ "$INSTALL_DIR" == *"|"* || "$INSTALL_DIR" == *"&"* ]]; then
  echo "error: --dir must not contain '|' or '&'" >&2
  exit 2
fi

PLAN_INSTALL=()
[[ "$INSTALL_MODS" -eq 1 ]] && PLAN_INSTALL+=(--install)
[[ "$DRY_RUN" -eq 1 ]] && PLAN_INSTALL+=(--dry-run)

echo "==> Sunrise quickstart profile=$PROFILE dir=$INSTALL_DIR remote=$REMOTE panel_port=$PANEL_PORT"
if [[ "$DRY_RUN" -eq 1 ]]; then
  "$SCRIPT_DIR/install-plugins.sh" \
    --profile "$PROFILE" \
    --catalog "$REPO_ROOT/catalog.json" \
    --base "$REPO_ROOT/sunrise-server.toml" \
    --out "$INSTALL_DIR" \
    "${PLAN_INSTALL[@]}"
  echo "dry-run: would create $INSTALL_DIR/{data,logs,bin}, panel.toml, start-sunrise.sh"
  bash "$SCRIPT_DIR/fetch-binaries.sh" --bin-dir "$INSTALL_DIR/bin" --dry-run
  echo "dry-run: would configure remote=$REMOTE"
  [[ -n "$PAPER_DIR" ]] && echo "dry-run: would migrate Paper directory $PAPER_DIR"
  exit 0
fi

mkdir -p "$INSTALL_DIR" "$INSTALL_DIR/data" "$INSTALL_DIR/logs"
[[ -L "$INSTALL_DIR" ]] && { echo "error: install dir must not be a symlink" >&2; exit 2; }
INSTALL_DIR="$(cd "$INSTALL_DIR" && pwd -P)"

cp "$REPO_ROOT/catalog.json" "$INSTALL_DIR/catalog.json"

install -m 0755 "$SCRIPT_DIR/fetch-binaries.sh" "$INSTALL_DIR/fetch-binaries.sh"
if [[ -z "${SUNRISE_SERVER_BIN:-}" && ! -x "$INSTALL_DIR/bin/sunrise-server" ]] || \
   [[ -z "${SUNRISE_PANEL_BIN:-}" && ! -x "$INSTALL_DIR/bin/sunrise-panel" ]]; then
  if [[ -z "$(command -v sunrise-server || true)" || -z "$(command -v sunrise-panel || true)" ]]; then
    bash "$INSTALL_DIR/fetch-binaries.sh" --bin-dir "$INSTALL_DIR/bin"
  fi
fi

"$SCRIPT_DIR/install-plugins.sh" \
  --profile "$PROFILE" \
  --catalog "$INSTALL_DIR/catalog.json" \
  --base "$REPO_ROOT/sunrise-server.toml" \
  --out "$INSTALL_DIR" \
  --manifest "$INSTALL_DIR/sunrise-server.toml" \
  --mods-dir "$INSTALL_DIR/data/sunrise-mods" \
  "${PLAN_INSTALL[@]}"

if [[ -n "$PAPER_DIR" ]]; then
  echo "==> Migrating Paper server into $INSTALL_DIR/data"
  "$SCRIPT_DIR/migrate-from-paper.sh" --paper "$PAPER_DIR" --out "$INSTALL_DIR/data" --accept-unmapped-plugins --yes
fi

if [[ ! -f "$INSTALL_DIR/panel.toml" ]]; then
  sed -e "s|/srv/sunrise|$INSTALL_DIR|g" \
      -e "s|127.0.0.1:8130|127.0.0.1:$PANEL_PORT|g" \
      "$REPO_ROOT/panel.toml.example" > "$INSTALL_DIR/panel.toml"
  chmod 0600 "$INSTALL_DIR/panel.toml"
  echo "==> Wrote $INSTALL_DIR/panel.toml (edit public_origin and paths before exposing it)"
fi

for unit in sunrise-server.service sunrise-panel.service; do
  sed "s|__INSTALL_DIR__|$INSTALL_DIR|g" "$REPO_ROOT/scripts/$unit.example" > "$INSTALL_DIR/$unit"
  chmod 0644 "$INSTALL_DIR/$unit"
done

cat > "$INSTALL_DIR/start-sunrise.sh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
DIR=$(printf '%q' "$INSTALL_DIR")

resolve_bins() {
  PANEL_BIN="\${SUNRISE_PANEL_BIN:-}"
  SERVER_BIN="\${SUNRISE_SERVER_BIN:-}"
  [[ -n "\$PANEL_BIN" ]] || { [[ -x "\$DIR/bin/sunrise-panel" ]] && PANEL_BIN="\$DIR/bin/sunrise-panel"; }
  [[ -n "\$PANEL_BIN" ]] || PANEL_BIN="\$(command -v sunrise-panel || true)"
  [[ -n "\$SERVER_BIN" ]] || { [[ -x "\$DIR/bin/sunrise-server" ]] && SERVER_BIN="\$DIR/bin/sunrise-server"; }
  [[ -n "\$SERVER_BIN" ]] || SERVER_BIN="\$(command -v sunrise-server || true)"
}

resolve_bins
if [[ -z "\$SERVER_BIN" || ( -z "\$PANEL_BIN" && -f "\$DIR/panel.toml" ) ]]; then
  if [[ -x "\$DIR/fetch-binaries.sh" ]]; then
    "\$DIR/fetch-binaries.sh" --bin-dir "\$DIR/bin"
    resolve_bins
  fi
fi
if [[ -n "\$PANEL_BIN" && -f "\$DIR/panel.toml" ]]; then
  "\$PANEL_BIN" serve --config "\$DIR/panel.toml" >"\$DIR/logs/panel.log" 2>&1 &
  PANEL_PID=\$!
  trap 'kill "\$PANEL_PID" 2>/dev/null || true' EXIT INT TERM
fi
if [[ -z "\$SERVER_BIN" ]]; then
  echo "sunrise-server not found; prebuilt download from https://github.com/darkliro/sunrise-starter/releases/latest/download unavailable. Build it with docker compose or GitHub Actions and place it in \$DIR/bin or on PATH" >&2
  exit 127
fi
if [[ ! -f "\$DIR/data/server.toml" ]]; then
  "\$SERVER_BIN" --dir "\$DIR/data" init
fi
exec "\$SERVER_BIN" --dir "\$DIR/data" run
EOF
chmod 0755 "$INSTALL_DIR/start-sunrise.sh"

if [[ "$REMOTE" != "none" ]]; then
  "$SCRIPT_DIR/setup-remote.sh" "$REMOTE" --panel-port "$PANEL_PORT" || true
fi

echo
echo "Prepared $INSTALL_DIR:"
echo "  manifest:  $INSTALL_DIR/sunrise-server.toml"
echo "  panel:     $INSTALL_DIR/panel.toml"
echo "  launcher:  $INSTALL_DIR/start-sunrise.sh"
echo "  systemd:   $INSTALL_DIR/sunrise-server.service + sunrise-panel.service"

if [[ "$START" -ne 1 ]]; then
  exit 0
fi

SERVER_BIN="${SUNRISE_SERVER_BIN:-}"
[[ -n "$SERVER_BIN" ]] || { [[ -x "$INSTALL_DIR/bin/sunrise-server" ]] && SERVER_BIN="$INSTALL_DIR/bin/sunrise-server"; }
[[ -n "$SERVER_BIN" ]] || SERVER_BIN="$(command -v sunrise-server || true)"
PANEL_BIN="${SUNRISE_PANEL_BIN:-}"
[[ -n "$PANEL_BIN" ]] || { [[ -x "$INSTALL_DIR/bin/sunrise-panel" ]] && PANEL_BIN="$INSTALL_DIR/bin/sunrise-panel"; }
[[ -n "$PANEL_BIN" ]] || PANEL_BIN="$(command -v sunrise-panel || true)"
if [[ -z "$SERVER_BIN" ]]; then
  echo
  echo "sunrise-server binary not found; files are ready. Build the bundle (docker compose build / GitHub Actions),"
  echo "place bin/sunrise-server + bin/sunrise-panel in $INSTALL_DIR/bin or on PATH, then run: $INSTALL_DIR/start-sunrise.sh"
  exit 0
fi

echo "==> Starting sunrise-panel and sunrise-server"
if [[ -n "$PANEL_BIN" && -f "$INSTALL_DIR/panel.toml" ]]; then
  "$PANEL_BIN" serve --config "$INSTALL_DIR/panel.toml" >"$INSTALL_DIR/logs/panel.log" 2>&1 &
  PANEL_PID=$!
  trap 'kill "$PANEL_PID" 2>/dev/null || true' EXIT INT TERM
  echo "panel pid=$PANEL_PID log=$INSTALL_DIR/logs/panel.log"
fi
exec "$SERVER_BIN" --dir "$INSTALL_DIR/data" run
