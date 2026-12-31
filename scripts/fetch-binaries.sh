#!/usr/bin/env bash
# Download prebuilt sunrise-server and sunrise-panel binaries from sunrise-starter releases.
# Verifies each binary against SHA256SUMS.txt when the release publishes one.
set -euo pipefail

RELEASE_BASE_URL="${SUNRISE_RELEASE_URL:-https://github.com/darkliro/sunrise-starter/releases/latest/download}"
BIN_DIR=""
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: scripts/fetch-binaries.sh [--bin-dir DIR] [--dry-run]

Download prebuilt sunrise-server and sunrise-panel binaries for Linux x86_64 or
aarch64 from the latest sunrise-starter GitHub Release into DIR.

Environment:
  SUNRISE_RELEASE_URL   Release download base URL
                        (default: https://github.com/darkliro/sunrise-starter/releases/latest/download)
  SUNRISE_BIN_DIR       Default binary directory (default: ./bin)

Checksums are verified against SHA256SUMS.txt when available. If the release,
checksum file, or asset is unavailable, the script prints a clear fallback
message and exits 0 so callers can continue preparing the install tree.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --bin-dir)
      [[ $# -ge 2 ]] || { echo "error: --bin-dir requires a value" >&2; exit 2; }
      BIN_DIR="$2"
      shift 2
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

BIN_DIR="${BIN_DIR:-${SUNRISE_BIN_DIR:-$PWD/bin}}"

case "$(uname -s):$(uname -m)" in
  Linux:x86_64|Linux:amd64)
    TARGET="x86_64-unknown-linux-gnu"
    ;;
  Linux:aarch64|Linux:arm64)
    TARGET="aarch64-unknown-linux-gnu"
    ;;
  *)
    echo "warning: no prebuilt Sunrise binaries for $(uname -s) $(uname -m); skipping download (fallback: build sunrise-server and sunrise-panel manually)" >&2
    exit 0
    ;;
esac

SERVER_ARCHIVE="sunrise-server-${TARGET}.tar.gz"
PANEL_ASSET="sunrise-panel-${TARGET}"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "dry-run: would download ${SERVER_ARCHIVE} and ${PANEL_ASSET} from ${RELEASE_BASE_URL} into ${BIN_DIR}"
  echo "dry-run: would verify SHA-256 against SHA256SUMS.txt when available"
  exit 0
fi

if [[ -x "$BIN_DIR/sunrise-server" && -x "$BIN_DIR/sunrise-prepare" && \
      -x "$BIN_DIR/sunrise-client" && -x "$BIN_DIR/sunrise-panel" ]]; then
  exit 0
fi

if command -v curl >/dev/null 2>&1; then
  download() {
    curl -fsSL --retry 2 --connect-timeout 15 -o "$2" "$1" 2>/dev/null
  }
elif command -v wget >/dev/null 2>&1; then
  download() {
    wget -q -T 15 -O "$2" "$1" 2>/dev/null
  }
else
  echo "warning: curl or wget is required to download prebuilt binaries; skipping download (fallback: place sunrise-server and sunrise-panel in ${BIN_DIR} or on PATH)" >&2
  exit 0
fi

if command -v sha256sum >/dev/null 2>&1; then
  sha256() { sha256sum "$1" | awk '{print $1}'; }
elif command -v shasum >/dev/null 2>&1; then
  sha256() { shasum -a 256 "$1" | awk '{print $1}'; }
else
  echo "warning: sha256sum or shasum is required to verify prebuilt binaries; skipping download (fallback: place sunrise-server and sunrise-panel in ${BIN_DIR} or on PATH)" >&2
  exit 0
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

SUMS_FILE="$TMP_DIR/SHA256SUMS.txt"
if ! download "${RELEASE_BASE_URL}/SHA256SUMS.txt" "$SUMS_FILE"; then
  echo "warning: SHA256SUMS.txt is not available at ${RELEASE_BASE_URL}; skipping automatic binary download (fallback: place sunrise-server and sunrise-panel in ${BIN_DIR} or on PATH)" >&2
  exit 0
fi

fetch_one() {
  local label="$1"
  local asset="$2"
  local bin_name="$3"

  if [[ -x "$BIN_DIR/$bin_name" ]]; then
    return 0
  fi

  local expected
  expected="$(awk -v asset="$asset" '$2 == asset || $2 == "*" asset { print $1; exit }' "$SUMS_FILE")"
  if [[ -z "$expected" ]]; then
    echo "warning: no SHA256SUMS.txt entry for ${asset}; skipping ${label} download (fallback: place ${bin_name} in ${BIN_DIR} or on PATH)" >&2
    return 0
  fi

  local tmp_bin="$TMP_DIR/$bin_name"
  echo "==> Downloading ${label} (${asset})"
  if ! download "${RELEASE_BASE_URL}/${asset}" "$tmp_bin"; then
    echo "warning: prebuilt ${asset} is not available at ${RELEASE_BASE_URL}; skipping ${label} download (fallback: place ${bin_name} in ${BIN_DIR} or on PATH)" >&2
    return 0
  fi

  local actual
  actual="$(sha256 "$tmp_bin")"
  if [[ "$actual" != "$expected" ]]; then
    echo "error: SHA-256 mismatch for ${asset}: expected ${expected}, got ${actual}" >&2
    exit 1
  fi

  mkdir -p "$BIN_DIR"
  install -m 0755 "$tmp_bin" "$BIN_DIR/$bin_name"
  echo "==> Installed ${BIN_DIR}/${bin_name} (SHA-256 verified)"
}

fetch_server_bundle() {
  local expected
  expected="$(awk -v asset="$SERVER_ARCHIVE" '$2 == asset || $2 == "*" asset { print $1; exit }' "$SUMS_FILE")"
  if [[ -z "$expected" ]]; then
    echo "warning: no SHA256SUMS.txt entry for ${SERVER_ARCHIVE}; skipping server bundle download (fallback: place sunrise-server, sunrise-prepare and sunrise-client in ${BIN_DIR} or on PATH)" >&2
    return 0
  fi

  local archive="$TMP_DIR/$SERVER_ARCHIVE"
  echo "==> Downloading sunrise server bundle (${SERVER_ARCHIVE})"
  if ! download "${RELEASE_BASE_URL}/${SERVER_ARCHIVE}" "$archive"; then
    echo "warning: prebuilt ${SERVER_ARCHIVE} is not available at ${RELEASE_BASE_URL}; skipping server bundle download (fallback: place sunrise-server, sunrise-prepare and sunrise-client in ${BIN_DIR} or on PATH)" >&2
    return 0
  fi

  local actual
  actual="$(sha256 "$archive")"
  if [[ "$actual" != "$expected" ]]; then
    echo "error: SHA-256 mismatch for ${SERVER_ARCHIVE}: expected ${expected}, got ${actual}" >&2
    exit 1
  fi

  local extract_dir="$TMP_DIR/server-bundle"
  rm -rf "$extract_dir"
  mkdir -p "$extract_dir"
  if ! tar -xzf "$archive" -C "$extract_dir"; then
    echo "warning: failed to extract ${SERVER_ARCHIVE}; skipping server bundle install" >&2
    return 0
  fi

  mkdir -p "$BIN_DIR"
  local name
  for name in sunrise-server sunrise-prepare sunrise-client; do
    if [[ ! -f "$extract_dir/bin/$name" ]]; then
      echo "warning: ${SERVER_ARCHIVE} does not contain bin/${name}; skipping download" >&2
      return 0
    fi
    install -m 0755 "$extract_dir/bin/$name" "$BIN_DIR/$name"
    echo "==> Installed ${BIN_DIR}/${name} (SHA-256 verified)"
  done
}

fetch_server_bundle
fetch_one "sunrise-panel" "$PANEL_ASSET" "sunrise-panel"
