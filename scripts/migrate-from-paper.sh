#!/usr/bin/env bash
# Safe 3-minute Paper -> Sunrise migration helper.
# Read-only source, dry-run first, explicit confirmation, SHA-256 ledger, rollback command.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/migrate-from-paper.sh [options]

Migrate a Paper server directory to a native Sunrise server directory.

Options:
  --paper DIR           Existing Paper server directory (default: /srv/paper)
  --out DIR             Sunrise output directory (default: /srv/sunrise)
  --accept-unmapped-plugins  Record unmapped Paper plugins with port guidance instead of blocking
  --yes, -y             Skip the interactive confirmation prompt
  -h, --help            Show this help

Exit codes follow sunrise-plugin migrate: 0 clean, 2 blocked, 3 I/O,
4 source modified, 5 identity conflict, 6 staging verification failure.
EOF
}

PAPER_DIR="/srv/paper"
OUT_DIR="/srv/sunrise"
ACCEPT_UNMAPPED=0
ASSUME_YES=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --paper)
      [[ $# -ge 2 ]] || { echo "error: --paper requires a directory" >&2; exit 2; }
      PAPER_DIR="$2"
      shift 2
      ;;
    --out)
      [[ $# -ge 2 ]] || { echo "error: --out requires a directory" >&2; exit 2; }
      OUT_DIR="$2"
      shift 2
      ;;
    --accept-unmapped-plugins)
      ACCEPT_UNMAPPED=1
      shift
      ;;
    --yes|-y)
      ASSUME_YES=1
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

command -v sunrise-plugin >/dev/null 2>&1 || {
  echo "error: sunrise-plugin not found on PATH (install sunrise-sdk-bridge v0.9.3)" >&2
  exit 127
}

[[ -d "$PAPER_DIR" ]] || { echo "error: Paper directory not found: $PAPER_DIR" >&2; exit 2; }

PAPER_DIR="$(cd "$PAPER_DIR" && pwd -P)"
case "$OUT_DIR" in
  /*) ;;
  *) OUT_DIR="$(pwd -P)/$OUT_DIR" ;;
esac
if [[ "$OUT_DIR" == "$PAPER_DIR" || "$OUT_DIR" == "$PAPER_DIR"/* ]]; then
  echo "error: --out must not be inside the read-only Paper directory" >&2
  exit 2
fi
if [[ "$PAPER_DIR" == "$OUT_DIR"/* ]]; then
  echo "error: Paper directory must not be inside the Sunrise output directory" >&2
  exit 2
fi

REPORT_DIR="$OUT_DIR/.sunrise/migrate/reports"
STAGE_DIR="$OUT_DIR/.sunrise/migrate/stage"
mkdir -p "$REPORT_DIR"

PLUGIN_ARGS=()
if [[ "$ACCEPT_UNMAPPED" -eq 1 ]]; then
  PLUGIN_ARGS+=(--accept-unmapped-plugins)
fi

echo "==> [1/4] Scanning Paper server (read-only): $PAPER_DIR"
sunrise-plugin migrate scan "$PAPER_DIR" \
  ${PLUGIN_ARGS[@]+"${PLUGIN_ARGS[@]}"} \
  --report "$REPORT_DIR/scan.json"

echo
echo "==> [2/4] Dry-run migration plan (zero writes to source or target)"
sunrise-plugin migrate apply "$PAPER_DIR" --out "$OUT_DIR" --dry-run \
  ${PLUGIN_ARGS[@]+"${PLUGIN_ARGS[@]}"} \
  --report "$REPORT_DIR/dry-run.json"

if [[ "$ASSUME_YES" -ne 1 ]]; then
  echo
  if [[ ! -t 0 ]]; then
    echo "error: interactive confirmation requires a TTY; re-run with --yes to confirm non-interactively" >&2
    exit 2
  fi
  read -r -p "Apply this migration to $OUT_DIR? Source stays untouched. [y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Aborted; nothing was written."; exit 0 ;;
  esac
fi

echo
echo "==> [3/4] Staging migrated tree (verified hashes, no promotion yet)"
if [[ -e "$STAGE_DIR" ]]; then
  if [[ -d "$STAGE_DIR" ]] && [[ -z "$(ls -A "$STAGE_DIR")" ]]; then
    rmdir "$STAGE_DIR"
  else
    echo "error: staging directory is not empty: $STAGE_DIR" >&2
    echo "Move it aside or choose a different --out directory." >&2
    exit 3
  fi
fi
sunrise-plugin migrate apply "$PAPER_DIR" --out "$OUT_DIR" --stage "$STAGE_DIR" \
  ${PLUGIN_ARGS[@]+"${PLUGIN_ARGS[@]}"} \
  --report "$REPORT_DIR/stage.json"

echo
echo "==> [4/4] Promoting verified stage and recording SHA-256 ledger"
sunrise-plugin migrate apply "$PAPER_DIR" --out "$OUT_DIR" \
  ${PLUGIN_ARGS[@]+"${PLUGIN_ARGS[@]}"} \
  --report "$REPORT_DIR/apply.json"

RUN_ID="$(python3 - "$REPORT_DIR/apply.json" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as fh:
    print(json.load(fh).get("run_id", ""))
PY
)"

LEDGER="$OUT_DIR/.sunrise/migrate/migration-ledger.json"
echo
echo "Migration complete."
echo "Ledger: $LEDGER"
if [[ -n "$RUN_ID" ]]; then
  echo "Rollback command:"
  echo "  sunrise-plugin migrate rollback --out '$OUT_DIR' '$RUN_ID'"
else
  echo "Rollback command:"
  echo "  sunrise-plugin migrate rollback --out '$OUT_DIR'"
fi
echo "The original Paper directory is unchanged: $PAPER_DIR"
