#!/usr/bin/env bash
# Generate a pinned 43-plugin catalog profile and optionally install SHA-256 verified .smod files.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"

PROFILE="${SUNRISE_PROFILE:-smp-core}"
CATALOG="$REPO_ROOT/catalog.json"
BASE_MANIFEST="$REPO_ROOT/sunrise-server.toml"
OUT_DIR="$REPO_ROOT"
MANIFEST=""
MODS_DIR=""
INSTALL=0
VERIFY=0
FORCE=0
DRY_RUN=0
LIST=0

usage() {
  cat <<'EOF'
Usage: scripts/install-plugins.sh [options]

Prepare a Sunrise SMP starter profile from the pinned catalog.json.

Options:
  --profile NAME       minimal | smp-core | full-43 (default: $SUNRISE_PROFILE or smp-core)
  --catalog FILE       Pinned catalog.json (default: ./catalog.json)
  --base FILE          Base sunrise-server.toml template (default: ./sunrise-server.toml)
  --out DIR            Output directory for manifest/mods list (default: repository root)
  --manifest FILE      Output manifest path (default: <out>/sunrise-server.toml)
  --mods-dir DIR       Mod output directory (default: <out>/sunrise-mods)
  --install            Download .smod releases and verify SHA-256 into --mods-dir
  --verify             Verify already-installed .smod files against catalog.json
  --force              Re-download mismatching .smod files
  --dry-run            Validate catalog/profile and print the plan without writing
  --list               List profiles and plugin counts
  -h, --help           Show this help

Environment:
  SUNRISE_PROFILE      Default profile (minimal, smp-core, full-43)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)
      [[ $# -ge 2 ]] || { echo "error: --profile requires a value" >&2; exit 2; }
      PROFILE="$2"
      shift 2
      ;;
    --catalog)
      [[ $# -ge 2 ]] || { echo "error: --catalog requires a file" >&2; exit 2; }
      CATALOG="$2"
      shift 2
      ;;
    --base)
      [[ $# -ge 2 ]] || { echo "error: --base requires a file" >&2; exit 2; }
      BASE_MANIFEST="$2"
      shift 2
      ;;
    --out)
      [[ $# -ge 2 ]] || { echo "error: --out requires a directory" >&2; exit 2; }
      OUT_DIR="$2"
      shift 2
      ;;
    --manifest)
      [[ $# -ge 2 ]] || { echo "error: --manifest requires a file" >&2; exit 2; }
      MANIFEST="$2"
      shift 2
      ;;
    --mods-dir)
      [[ $# -ge 2 ]] || { echo "error: --mods-dir requires a directory" >&2; exit 2; }
      MODS_DIR="$2"
      shift 2
      ;;
    --install)
      INSTALL=1
      shift
      ;;
    --verify)
      VERIFY=1
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --list)
      LIST=1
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

command -v python3 >/dev/null 2>&1 || {
  echo "error: python3 is required for catalog validation and manifest generation" >&2
  exit 127
}

ARGS=(
  --profile "$PROFILE"
  --catalog "$CATALOG"
  --base "$BASE_MANIFEST"
  --out "$OUT_DIR"
)
[[ -n "$MANIFEST" ]] && ARGS+=(--manifest "$MANIFEST")
[[ -n "$MODS_DIR" ]] && ARGS+=(--mods-dir "$MODS_DIR")
[[ "$INSTALL" -eq 1 ]] && ARGS+=(--install)
[[ "$VERIFY" -eq 1 ]] && ARGS+=(--verify)
[[ "$FORCE" -eq 1 ]] && ARGS+=(--force)
[[ "$DRY_RUN" -eq 1 ]] && ARGS+=(--dry-run)
[[ "$LIST" -eq 1 ]] && ARGS+=(--list)

exec python3 "$SCRIPT_DIR/install_plugins.py" "${ARGS[@]}"
