#!/usr/bin/env python3
"""Generate a Sunrise server manifest and optionally install verified .smod plugins.

All plugin identities, versions, digests and download URLs come from the pinned
catalog.json. Paths are derived only from validated plugin ids; symlinks and
path traversal are refused for every write and every downloaded artifact.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import ssl
import stat
import sys
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

EXPECTED_SDK = "v8.2.0"
EXPECTED_SDK_BARE = "8.2.0"
EXPECTED_BRIDGE = "0.9.3"
ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,63}$")
SEMVER_RE = re.compile(r"^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$")
SHA_RE = re.compile(r"^[0-9a-f]{64}$")

PROFILES: dict[str, list[str] | None] = {
    "minimal": [
        "sunrise-vault",
        "sunrise-perms",
        "sunrise-essentials",
        "sunrise-worldguard",
        "sunrise-claims",
        "sunrise-moderation",
    ],
    "smp-core": [
        "sunrise-perms",
        "sunrise-vault",
        "sunrise-essentials",
        "sunrise-worldguard",
        "sunrise-claims",
        "sunrise-moderation",
        "sunrise-chat",
        "sunrise-tab",
        "sunrise-coreprotect",
        "sunrise-backups",
        "sunrise-spark",
        "sunrise-watchtower",
    ],
    "full-43": None,
}

PROFILE_DESCRIPTIONS = {
    "minimal": "6 essential plugins (economy, permissions, essentials, protection, claims, moderation)",
    "smp-core": "12 core SMP plugins (minimal + chat, tab, coreprotect, backups, spark, watchtower)",
    "full-43": "all 43 Production catalog plugins",
}


class InstallError(RuntimeError):
    pass


def fail(message: str) -> None:
    raise InstallError(message)


def refuse_symlink(path: Path, label: str) -> None:
    if path.is_symlink():
        fail(f"{label} must not be a symlink: {path}")


def ensure_safe_dir(path: Path, label: str) -> Path:
    refuse_symlink(path, label)
    if path.exists() and not path.is_dir():
        fail(f"{label} exists and is not a directory: {path}")
    path.mkdir(parents=True, exist_ok=True)
    refuse_symlink(path, label)
    return path.resolve()


def ensure_no_symlink_ancestors(path: Path, label: str) -> None:
    """Refuse symlinks in any existing component from root down to path."""
    absolute = Path(os.path.abspath(path))
    current = Path(absolute.anchor or "/")
    for part in absolute.parts[1:]:
        current = current / part
        if current.is_symlink():
            fail(f"{label} traverses a symlink: {current}")


def load_catalog(catalog_path: Path, required_count: int | None) -> dict:
    refuse_symlink(catalog_path, "catalog")
    if not catalog_path.is_file():
        fail(f"catalog not found: {catalog_path}")
    try:
        raw = catalog_path.read_text(encoding="utf-8")
        catalog = json.loads(raw)
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        fail(f"invalid catalog {catalog_path}: {exc}")
    if not isinstance(catalog, dict):
        fail("catalog root must be a JSON object")
    if catalog.get("schema_version") != 1:
        fail("catalog schema_version must be 1")
    if catalog.get("sdk_version") != EXPECTED_SDK or catalog.get("sdk") != EXPECTED_SDK_BARE:
        fail(f"catalog SDK mismatch: expected {EXPECTED_SDK}, got {catalog.get('sdk_version')!r}")
    if catalog.get("bridge") != EXPECTED_BRIDGE:
        fail(f"catalog bridge mismatch: expected {EXPECTED_BRIDGE}, got {catalog.get('bridge')!r}")
    plugins = catalog.get("plugins")
    if not isinstance(plugins, list) or not plugins:
        fail("catalog plugins must be a non-empty list")
    if required_count is not None and len(plugins) != required_count:
        fail(f"catalog must contain {required_count} plugins, got {len(plugins)}")

    seen: set[str] = set()
    normalized = []
    for index, entry in enumerate(plugins):
        if not isinstance(entry, dict):
            fail(f"catalog plugin #{index} must be an object")
        pid = entry.get("id")
        version = entry.get("version")
        digest = entry.get("sha256")
        url = entry.get("smod_url")
        if not isinstance(pid, str) or not ID_RE.fullmatch(pid):
            fail(f"catalog plugin #{index} has an unsafe id: {pid!r}")
        if pid in seen:
            fail(f"duplicate plugin id in catalog: {pid}")
        seen.add(pid)
        if not isinstance(version, str) or not SEMVER_RE.fullmatch(version):
            fail(f"plugin {pid} has an invalid version: {version!r}")
        if not isinstance(digest, str) or not SHA_RE.fullmatch(digest):
            fail(f"plugin {pid} has an invalid sha256 digest")
        if entry.get("sdk_tag") != EXPECTED_SDK:
            fail(f"plugin {pid} sdk_tag must be {EXPECTED_SDK}")
        if not isinstance(url, str) or len(url) > 2048:
            fail(f"plugin {pid} has an invalid smod_url")
        parsed = urllib.parse.urlparse(url)
        if parsed.scheme != "https" or parsed.hostname != "github.com":
            fail(f"plugin {pid} smod_url must be an https://github.com URL")
        if parsed.username or parsed.password or parsed.query or parsed.fragment:
            fail(f"plugin {pid} smod_url must not contain credentials, query or fragment")
        path_parts = parsed.path.lstrip("/").split("/")
        if not parsed.path.startswith("/") or any(
            part in ("", ".", "..") for part in path_parts
        ):
            fail(f"plugin {pid} smod_url contains an unsafe path segment")
        if not parsed.path.endswith(".smod") or "/../" in parsed.path:
            fail(f"plugin {pid} smod_url must point to a .smod release asset")
        normalized.append(
            {
                "id": pid,
                "name": str(entry.get("name", pid)),
                "version": version,
                "sha256": digest,
                "smod_url": url,
                "category": str(entry.get("category", "")),
            }
        )
    catalog["plugins"] = normalized
    return catalog


def select_plugins(catalog: dict, profile: str) -> list[dict]:
    if profile not in PROFILES:
        fail(f"unknown profile {profile!r}; expected one of: {', '.join(PROFILES)}")
    by_id = {plugin["id"]: plugin for plugin in catalog["plugins"]}
    wanted = PROFILES[profile]
    if wanted is None:
        if len(by_id) != 43:
            fail(f"full-43 requires 43 catalog plugins, found {len(by_id)}")
        return list(catalog["plugins"])
    missing = [pid for pid in wanted if pid not in by_id]
    if missing:
        fail(f"profile {profile} references plugins missing from catalog: {', '.join(missing)}")
    wanted_set = set(wanted)
    return [plugin for plugin in catalog["plugins"] if plugin["id"] in wanted_set]


def strip_plugins_section(base_text: str) -> str:
    out: list[str] = []
    skipping = False
    for line in base_text.splitlines():
        stripped = line.strip()
        if stripped == "[[plugins]]":
            skipping = True
            continue
        if skipping:
            if stripped.startswith("[") and stripped.endswith("]"):
                skipping = False
            else:
                continue
        out.append(line)
    text = "\n".join(out).rstrip() + "\n"
    return text


def render_manifest(base_text: str, plugins: list[dict], profile: str) -> str:
    head = strip_plugins_section(base_text)
    lines = [
        head.rstrip(),
        "",
        f"# Profile: {profile} ({PROFILE_DESCRIPTIONS[profile]}).",
        "# Generated from catalog.json with strict SHA-256 pins; zero WASM.",
        "# Command cohabitation: run the bridge with CommandConflictPolicy::SkipDuplicates.",
        "# Owners under SkipDuplicates: vault keeps bal/balance, pay, eco;",
        "# moderation keeps ban/tempban/unban/mute/unmute/kick; chat keeps msg(m), reply(r), ignore.",
        "",
    ]
    for plugin in plugins:
        lines.extend(
            [
                "[[plugins]]",
                f'id = "{plugin["id"]}"',
                f'version = "{plugin["version"]}"',
                f'source = "catalog"',
                f'sha256 = "{plugin["sha256"]}"',
                'commit = ""',
                "enabled = true",
                "",
            ]
        )
    return "\n".join(lines)


def atomic_write_text(target: Path, content: str, label: str) -> None:
    refuse_symlink(target, label)
    ensure_no_symlink_ancestors(target.parent, label)
    parent = target.parent.resolve()
    if parent.is_symlink():
        fail(f"{label} parent must not be a symlink: {parent}")
    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}.", suffix=".tmp", dir=parent)
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(tmp_path, 0o644)
        if target.exists() and not target.is_file():
            fail(f"{label} target is not a regular file: {target}")
        os.replace(tmp_path, target)
    except BaseException:
        try:
            tmp_path.unlink()
        except OSError:
            pass
        raise


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download_verified(plugin: dict, mods_dir: Path, force: bool) -> str:
    pid = plugin["id"]
    dest = mods_dir / f"{pid}.smod"
    if dest.parent.resolve() != mods_dir:
        fail(f"refusing plugin path outside mods dir: {dest}")
    refuse_symlink(dest, f"plugin {pid}")
    if dest.exists():
        if not dest.is_file():
            fail(f"plugin target is not a regular file: {dest}")
        if not force and sha256_file(dest) == plugin["sha256"]:
            return "present"
    context = ssl.create_default_context()
    request = urllib.request.Request(
        plugin["smod_url"],
        headers={"User-Agent": "sunrise-starter/install-plugins"},
    )
    fd, tmp_name = tempfile.mkstemp(prefix=f".{pid}.", suffix=".tmp", dir=mods_dir)
    tmp_path = Path(tmp_name)
    try:
        total = 0
        max_bytes = 256 * 1024 * 1024
        with urllib.request.urlopen(request, timeout=60, context=context) as response:
            final_url = urllib.parse.urlparse(response.geturl())
            if final_url.scheme != "https":
                fail(f"plugin {pid} redirected to a non-HTTPS URL")
            with os.fdopen(fd, "wb") as handle:
                while True:
                    chunk = response.read(1024 * 1024)
                    if not chunk:
                        break
                    total += len(chunk)
                    if total > max_bytes:
                        fail(f"plugin {pid} download exceeds {max_bytes} bytes")
                    handle.write(chunk)
                handle.flush()
                os.fsync(handle.fileno())
        actual = sha256_file(tmp_path)
        if actual != plugin["sha256"]:
            fail(f"plugin {pid} SHA-256 mismatch: expected {plugin['sha256']}, got {actual}")
        if stat.S_IMODE(tmp_path.stat().st_mode) != 0o644:
            os.chmod(tmp_path, 0o644)
        refuse_symlink(dest, f"plugin {pid}")
        os.replace(tmp_path, dest)
        return "downloaded"
    except BaseException:
        try:
            tmp_path.unlink()
        except OSError:
            pass
        raise


def verify_existing(plugin: dict, mods_dir: Path) -> str:
    dest = mods_dir / f"{plugin['id']}.smod"
    if not dest.exists():
        return "missing"
    refuse_symlink(dest, f"plugin {plugin['id']}")
    if not dest.is_file():
        fail(f"plugin target is not a regular file: {dest}")
    actual = sha256_file(dest)
    if actual != plugin["sha256"]:
        fail(
            f"plugin {plugin['id']} digest mismatch: expected {plugin['sha256']}, got {actual}"
        )
    return "ok"


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", default=os.environ.get("SUNRISE_PROFILE", "smp-core"))
    parser.add_argument("--catalog", required=True)
    parser.add_argument("--base", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--manifest", default="")
    parser.add_argument("--mods-dir", default="")
    parser.add_argument("--install", action="store_true", help="download .smod files")
    parser.add_argument("--verify", action="store_true", help="verify already installed .smod files")
    parser.add_argument("--force", action="store_true", help="redownload mismatching .smod files")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args(argv)

    catalog_path = Path(args.catalog)
    required = 43 if args.profile == "full-43" else None
    catalog = load_catalog(catalog_path, required)
    if args.list:
        for name in PROFILES:
            plugins = select_plugins(catalog, name)
            print(f"{name}\t{len(plugins)}\t{PROFILE_DESCRIPTIONS[name]}")
        return 0

    plugins = select_plugins(catalog, args.profile)
    base_path = Path(args.base)
    refuse_symlink(base_path, "base manifest")
    if not base_path.is_file():
        fail(f"base manifest not found: {base_path}")
    base_text = base_path.read_text(encoding="utf-8")
    manifest_text = render_manifest(base_text, plugins, args.profile)

    out_dir = Path(args.out)
    manifest_path = Path(args.manifest) if args.manifest else out_dir / "sunrise-server.toml"
    mods_dir = Path(args.mods_dir) if args.mods_dir else out_dir / "sunrise-mods"
    mods_txt = out_dir / "sunrise-mods.txt"

    if args.dry_run:
        print(
            f"profile={args.profile} plugins={len(plugins)} manifest={manifest_path} "
            f"mods_dir={mods_dir} install={args.install} verify={args.verify}"
        )
        for plugin in plugins:
            print(f"  {plugin['id']} {plugin['version']} {plugin['sha256']}")
        return 0

    ensure_no_symlink_ancestors(out_dir, "output directory")
    out_resolved = ensure_safe_dir(out_dir, "output directory")
    for target in (manifest_path, mods_txt):
        resolve_target = target.resolve(strict=False)
        if out_resolved not in resolve_target.parents and resolve_target.parent != out_resolved:
            if target.parent.resolve(strict=False) != out_resolved:
                # Allow explicit manifest path only when its parent is a safe existing dir.
                ensure_no_symlink_ancestors(target.parent, f"target {target}")
        ensure_no_symlink_ancestors(target.parent, f"target {target}")
        ensure_safe_dir(target.parent, f"target directory for {target}")

    atomic_write_text(manifest_path, manifest_text, "manifest")
    mods_lines = [
        "# Generated from catalog.json; one mod.<id>:true line enables a mod.",
        *[f"mod.{plugin['id']}:true" for plugin in plugins],
        "",
    ]
    atomic_write_text(mods_txt, "\n".join(mods_lines), "mods list")

    if args.verify or args.install:
        mods_resolved = ensure_safe_dir(mods_dir, "mods directory")
        if mods_resolved != mods_dir.resolve():
            fail(f"mods directory escaped its expected location: {mods_dir}")
        if args.verify:
            for plugin in plugins:
                status = verify_existing(plugin, mods_resolved)
                if status != "ok":
                    fail(f"plugin {plugin['id']} is not installed in {mods_resolved}")
                print(f"verified {plugin['id']} {plugin['version']}")
        if args.install:
            for plugin in plugins:
                status = download_verified(plugin, mods_resolved, args.force)
                print(f"{status} {plugin['id']} {plugin['version']}")

    print(
        f"Prepared profile {args.profile}: {len(plugins)} plugins -> {manifest_path} "
        f"(mods list: {mods_txt})"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv[1:]))
    except InstallError as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(2)
