#!/usr/bin/env bash
# Build sunrise-sdk-bridge as a Sunrise native mod dylib for one Linux target.
#
# Produces an output directory ready to unpack into the Sunrise server bundle:
#   libsunrise_sdk_bridge.so          native mod library (stamped build identity)
#   libstd-<hash>.so                  shared Rust std matching Sunrise (rpath $ORIGIN)
#   native-mods.json                  loader record beside sunrise-client/sunrise-server
#   sunrise-native-mods/<id>/         validated native mod package folder
set -euo pipefail

BRIDGE_DIR=""
SUNRISE_DIR=""
TARGET=""
OUT_DIR=""
COMMIT=""

usage() {
  cat <<'EOF'
Usage: scripts/build-sdk-bridge-mod.sh --bridge-dir DIR --sunrise-dir DIR \
         --target TARGET --out DIR [--commit SHA]

Environment:
  SUNRISE_GAME_BUILD_ID   Build id stamped in the library (default: local)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --bridge-dir)
      [[ $# -ge 2 ]] || { echo "error: --bridge-dir requires a directory" >&2; exit 2; }
      BRIDGE_DIR="$2"
      shift 2
      ;;
    --sunrise-dir)
      [[ $# -ge 2 ]] || { echo "error: --sunrise-dir requires a directory" >&2; exit 2; }
      SUNRISE_DIR="$2"
      shift 2
      ;;
    --target)
      [[ $# -ge 2 ]] || { echo "error: --target requires a value" >&2; exit 2; }
      TARGET="$2"
      shift 2
      ;;
    --out)
      [[ $# -ge 2 ]] || { echo "error: --out requires a directory" >&2; exit 2; }
      OUT_DIR="$2"
      shift 2
      ;;
    --commit)
      [[ $# -ge 2 ]] || { echo "error: --commit requires a value" >&2; exit 2; }
      COMMIT="$2"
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

[[ -n "$BRIDGE_DIR" && -d "$BRIDGE_DIR" ]] || { echo "error: --bridge-dir is required and must exist" >&2; exit 2; }
[[ -n "$SUNRISE_DIR" && -d "$SUNRISE_DIR" ]] || { echo "error: --sunrise-dir is required and must exist" >&2; exit 2; }
[[ -n "$TARGET" ]] || { echo "error: --target is required" >&2; exit 2; }
[[ -n "$OUT_DIR" ]] || { echo "error: --out is required" >&2; exit 2; }
COMMIT="${COMMIT:-$(git -C "$BRIDGE_DIR" rev-parse HEAD 2>/dev/null || echo unknown)}"

BRIDGE_DIR="$(cd "$BRIDGE_DIR" && pwd -P)"
SUNRISE_DIR="$(cd "$SUNRISE_DIR" && pwd -P)"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd -P)"

TEMPLATE="$SUNRISE_DIR/crates/sunrise-client/src/native_mod_entry.rs.template"
[[ -f "$TEMPLATE" ]] || { echo "error: missing native entry template: $TEMPLATE" >&2; exit 1; }
[[ -f "$BRIDGE_DIR/Cargo.toml" ]] || { echo "error: missing $BRIDGE_DIR/Cargo.toml" >&2; exit 1; }
[[ -f "$BRIDGE_DIR/sunrise-mod.toml" ]] || { echo "error: missing $BRIDGE_DIR/sunrise-mod.toml" >&2; exit 1; }

RUSTC_RELEASE="$(rustc -vV | sed -n 's/^release: //p')"
[[ -n "$RUSTC_RELEASE" ]] || { echo "error: could not read rustc release" >&2; exit 1; }
BUILD_ID="${SUNRISE_GAME_BUILD_ID:-local}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGED="$WORK/bridge"
mkdir -p "$STAGED"
# Copy the crate only; skip git metadata and any local build output.
tar -C "$BRIDGE_DIR" --exclude=.git --exclude=target --exclude=.sunrise -cf - . | tar -C "$STAGED" -xf -

python3 - "$STAGED" "$TEMPLATE" "$BUILD_ID" "$RUSTC_RELEASE" "$COMMIT" <<'PY'
import pathlib
import sys
import tomllib

staged = pathlib.Path(sys.argv[1])
template_path = pathlib.Path(sys.argv[2])
build_id, rustc_release, commit = sys.argv[3:6]

manifest = tomllib.loads((staged / "sunrise-mod.toml").read_text(encoding="utf-8"))
mod_id = manifest["id"]
version = manifest["version"]
side = manifest.get("side", "client")
side_variant = {"server": "Server", "client": "Client", "both": "Both"}[side]

# The native build route compiles the bridge root crate as a Rust dylib with
# a generated entry; drop local-only dev-dependencies and the workspace patch
# from the standalone staged crate.
cargo_path = staged / "Cargo.toml"
lines = []
skip = False
for line in cargo_path.read_text(encoding="utf-8").splitlines():
    stripped = line.strip()
    if stripped.startswith("[") and stripped.endswith("]"):
        skip = stripped == "[dev-dependencies]" or stripped.startswith("[patch")
    if not skip:
        lines.append(line)
text = "\n".join(lines).rstrip() + "\n"
if "\n[lib]" not in "\n" + text:
    text += '\n[lib]\nname = "sunrise_sdk_bridge"\ncrate-type = ["dylib"]\n'
cargo_path.write_text(text, encoding="utf-8")

template = template_path.read_text(encoding="utf-8")
identity = f"{build_id} {mod_id} {version} {rustc_release} {commit} none"
entry = (
    template.replace("/* MOD_ENTRIES */", f'        "{mod_id}" => crate::hooks,\n')
    .replace(
        "/* BUILT_MODS */",
        f'    mod_api::__private::native::BuiltMod {{ id: "{mod_id}", version: "{version}", side: mod_api::Side::{side_variant} }},\n',
    )
    .replace("/* NATIVE_BUILD */", identity)
)
if "/* MOD_ENTRIES */" in entry or "/* BUILT_MODS */" in entry or "/* NATIVE_BUILD */" in entry:
    raise SystemExit("native entry template markers were not all substituted")
(staged / "src" / "__sunrise_entry.rs").write_text(entry, encoding="utf-8")

lib_path = staged / "src" / "lib.rs"
root = lib_path.read_text(encoding="utf-8")
if "mod __sunrise_entry;" not in root:
    root = (
        root.rstrip()
        + '\n\n#[allow(unsafe_code)]\n#[path = "__sunrise_entry.rs"] mod __sunrise_entry;\n'
    )
    lib_path.write_text(root, encoding="utf-8")
PY

echo "==> Building sunrise-sdk-bridge native mod for ${TARGET}"
(
  cd "$STAGED"
  CARGO_TARGET_DIR="$WORK/target" cargo rustc \
    --release --lib --target "$TARGET" \
    -- -C prefer-dynamic \
       -C 'link-arg=-Wl,--disable-new-dtags' \
       -C 'link-arg=-Wl,-rpath,$ORIGIN'
)

LIB="$WORK/target/$TARGET/release/libsunrise_sdk_bridge.so"
[[ -f "$LIB" ]] || { echo "error: bridge dylib was not produced: $LIB" >&2; exit 1; }

LIBSTD_DIR="$(rustc --print target-libdir --target "$TARGET")"
LIBSTD="$(find "$LIBSTD_DIR" -maxdepth 1 -type f -name 'libstd-*.so' -print -quit)"
[[ -n "$LIBSTD" && -f "$LIBSTD" ]] || { echo "error: no shared libstd in $LIBSTD_DIR for $TARGET" >&2; exit 1; }

rm -rf "$OUT_DIR/libsunrise_sdk_bridge.so" "$OUT_DIR"/libstd-*.so "$OUT_DIR/native-mods.json" "$OUT_DIR/sunrise-native-mods"
cp "$LIB" "$OUT_DIR/libsunrise_sdk_bridge.so"
cp "$LIBSTD" "$OUT_DIR/$(basename "$LIBSTD")"
chmod 0755 "$OUT_DIR/libsunrise_sdk_bridge.so" "$OUT_DIR/$(basename "$LIBSTD")"

# Package folder: flat manifest, crate manifest, lockfile, license/readme and source.
MOD_ID="$(python3 -c 'import sys,tomllib; print(tomllib.loads(open(sys.argv[1]).read())["id"])' "$BRIDGE_DIR/sunrise-mod.toml")"
PKG="$OUT_DIR/sunrise-native-mods/$MOD_ID"
mkdir -p "$PKG"
for item in sunrise-mod.toml Cargo.toml Cargo.lock LICENSE LICENSE.md README.md assets data; do
  if [[ -e "$BRIDGE_DIR/$item" ]]; then
    cp -a "$BRIDGE_DIR/$item" "$PKG/"
  fi
done
cp -a "$BRIDGE_DIR/src" "$PKG/src"

SHA="$(sha256sum "$OUT_DIR/libsunrise_sdk_bridge.so" | awk '{print $1}')"
IDENTITY="$(python3 - "$STAGED/src/__sunrise_entry.rs" <<'PY'
import sys
text = open(sys.argv[1], encoding="utf-8").read()
marker = 'const IDENTITY: &std::ffi::CStr = c"'
start = text.index(marker) + len(marker)
end = text.index(' unwind";', start)
print(text[start:end])
PY
)"
python3 - "$OUT_DIR/native-mods.json" "$MOD_ID" "$SHA" "$IDENTITY" <<'PY'
import json, sys
path, mod_id, sha, identity = sys.argv[1:5]
record = {"libraries": [{
    "file": "libsunrise_sdk_bridge.so",
    "sha256": sha,
    "mod": mod_id,
    "identity": f"{identity} unwind",
}]}
open(path, "w", encoding="utf-8").write(json.dumps(record, separators=(",", ":")) + "\n")
PY
chmod 0644 "$OUT_DIR/native-mods.json"

echo "==> Built $(basename "$LIB") (identity: $IDENTITY unwind)"
echo "==> Runtime std: $(basename "$LIBSTD")"
echo "==> Package: $PKG"
