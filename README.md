# Sunrise Starter

[![Use this template](https://img.shields.io/badge/Use%20this%20template-sunrise--starter-2ea44f?logo=github)](https://github.com/darkliro/sunrise-starter/generate)

**One-click starter template** for a native Rust **Sunrise Minecraft server** — pick your plugins, build a zero-WASM native bundle in GitHub Actions or Docker, and optionally migrate an existing Paper server in about five minutes.

> [!TIP]
> Click **Use this template → Create a new repository** on GitHub, commit your plugin choices, and let the workflow build your server. No Rust toolchain needed on your admin host.

---

## Quickstart

### Option 0 — No Git? Use the `sunrise-setup` Guided GUI Wizard

Download the release archive for your OS from [`darkliro/sunrise-panel/releases`](https://github.com/darkliro/sunrise-panel/releases), extract it, run `sunrise-setup`, and open the printed loopback URL in your browser. Follow the 5-step wizard:

1. **Profile** — choose Small, Medium, or Expert, plus Vanilla or Modded.
2. **Plugins** — pick from the 23 native `.smod` plugins with pinned versions and checksums.
3. **World** — import an existing map or scan a Paper server.
4. **Configuration** — lossless `server.properties` import plus `sunrise-panel` setup.
5. **Provision** — generate the server files and admin token, then run the generated `start-sunrise.sh` (Linux/macOS) or `start-sunrise.bat` (Windows) from the target directory.

No Git repository, terminal, or local Rust toolchain required.

### 1. Pick your plugins in `sunrise-server.toml`

The starter manifest is pinned to Sunrise Server `v0.9.0`, SDK `8.2.0`, and a sensible SMP baseline (permissions, economy, essentials, protection, moderation, chat, tab, logging, backups, diagnostics, and `sunrise-panel`).

- Add or remove `[[plugins]]` entries from the **23-plugin catalog** below (each entry has a pinned version + SHA-256).
- Replace `security.signers = ["ed25519:REPLACE_WITH_TRUSTED_RELEASE_SIGNER"]` with your trusted release signer key IDs.
- Validate locally if you have the CLI:

  ```sh
  sunrise-plugin server-build sunrise-server.toml --validate-only
  ```

### 2. Build with GitHub Actions or Docker

**GitHub Actions (recommended, zero local Rust).** Push to `main` to validate and build native `x86_64` / `aarch64` bundles; push a `v*` tag to attach the verified tarballs, `SHA256SUMS`, provenance attestation, and release assets.

```sh
git tag v0.1.0 && git push origin v0.1.0
```

**Docker (one command).** Put owner-supplied Minecraft server files in `./resources` (mounted read-only), then:

```sh
docker compose up -d
```

This builds the native server + `sunrise-panel` into a non-root slim Debian image, persists state in `./data`, exposes `25565/tcp`, and binds the panel to `127.0.0.1:8130`.

### 3. Optional: migrate from Paper in 5 minutes

Copy your certified Paper data (LuckPerms, EssentialsX, WorldGuard, GriefPrevention, CoreProtect, LiteBans) with a read-only source, dry-run preview, and full rollback:

```sh
./scripts/migrate-from-paper.sh --paper /srv/paper --out /srv/sunrise
```

See [5-Minute Paper Migration](#5-minute-paper-migration) for details.

---

## 23-Plugin Native `.smod` Catalog

Every Sunrise plugin is a native Rust `.smod` (zero WASM) with a pinned release digest. Full machine-readable catalog: [`darkliro/sunrise-plugins/catalog.json`](https://github.com/darkliro/sunrise-plugins).

### Core Ops

| Plugin | Version | What it does |
| --- | --- | --- |
| [`sunrise-perms`](https://github.com/darkliro/sunrise-perms) | `0.1.0` | Permissions, groups, inheritance & meta (LuckPerms-compatible) |
| [`sunrise-papi`](https://github.com/darkliro/sunrise-papi) | `0.1.0` | Placeholder expansion engine (PlaceholderAPI-compatible) |
| [`sunrise-vault`](https://github.com/darkliro/sunrise-vault) | `0.1.0` | Economy & service bridge API (Vault-compatible) |
| [`sunrise-coreprotect`](https://github.com/darkliro/sunrise-coreprotect) | `0.2.0` | Block, container & entity logging with rollback, restore & preview (CoreProtect-compatible) |
| [`sunrise-spark`](https://github.com/darkliro/sunrise-spark) | `0.2.0` | TPS/MSPT diagnostics, host metrics, census hotspots, ping monitor & slow-tick alerts (spark-compatible) |
| [`sunrise-clearlag`](https://github.com/darkliro/sunrise-clearlag) | `0.2.0` | Adaptive budgeted entity/item cleanup with registry protection and tiered thresholds |
| [`sunrise-backups`](https://github.com/darkliro/sunrise-backups) | `0.2.0` | Quiesced `.tar.gz` world snapshots with manifest v2, checksum verification, pinning & rotation |
| [`sunrise-watchtower`](https://github.com/darkliro/sunrise-watchtower) | `0.1.0` | SRE watchdog for plugin health, tick-budget overruns, graceful drain & audit alerts |

### Protection & Moderation

| Plugin | Version | What it does |
| --- | --- | --- |
| [`sunrise-worldguard`](https://github.com/darkliro/sunrise-worldguard) | `0.1.0` | Region protection & flags (WorldGuard-compatible) |
| [`sunrise-claims`](https://github.com/darkliro/sunrise-claims) | `0.1.0` | Land claiming & trust management (GriefPrevention-compatible) |
| [`sunrise-moderation`](https://github.com/darkliro/sunrise-moderation) | `0.1.0` | Bans, tempbans, mutes, warns, kicks & history (LiteBans-compatible) |
| [`sunrise-banitem`](https://github.com/darkliro/sunrise-banitem) | `0.2.0` | Hot-reloadable crash-item & dupe-item guard with NBT predicates & per-world rules |
| [`sunrise-combatlog`](https://github.com/darkliro/sunrise-combatlog) | `0.1.0` | PvP combat tagging with anti-log penalties plus command, pearl & elytra restrictions |

### Economy & Gameplay

| Plugin | Version | What it does |
| --- | --- | --- |
| [`sunrise-essentials`](https://github.com/darkliro/sunrise-essentials) | `0.1.0` | Core server commands, homes, warps & kits (EssentialsX-compatible) |
| [`sunrise-market`](https://github.com/darkliro/sunrise-market) | `0.1.0` | Crash-safe auction house with escrow, atomic inventory locks & Vault integration |
| [`sunrise-worldedit`](https://github.com/darkliro/sunrise-worldedit) | `0.1.0` | World editing, selections, schematics & brushes (WorldEdit-compatible) |
| [`sunrise-multiverse`](https://github.com/darkliro/sunrise-multiverse) | `0.1.0` | Multi-world management & teleportation (Multiverse-Core-compatible) |
| [`sunrise-chunky`](https://github.com/darkliro/sunrise-chunky) | `0.1.0` | Chunk pre-generation (Chunky-compatible) |
| [`sunrise-chunkloaders`](https://github.com/darkliro/sunrise-chunkloaders) | `0.1.1` | Offline & force-loaded chunk manager with resync, quota rollback & freeze/unfreeze |
| [`sunrise-miningworlds`](https://github.com/darkliro/sunrise-miningworlds) | `0.1.0` | Scheduled mining-world provisioning, safe evacuation, seed rotation & audited resets |

### Chat, UI & Utilities

| Plugin | Version | What it does |
| --- | --- | --- |
| [`sunrise-chat`](https://github.com/darkliro/sunrise-chat) | `0.1.0` | Channel-based chat with rich formatting, mentions, ignore, anti-spam & moderation hooks |
| [`sunrise-tab`](https://github.com/darkliro/sunrise-tab) | `0.1.0` | Tablist, header/footer & scoreboard formatting (TAB-compatible) |
| [`sunrise-menus`](https://github.com/darkliro/sunrise-menus) | `0.1.0` | Inventory GUI menus (DeluxeMenus-compatible) |

---

## `sunrise-panel` — Zero-Tax Control Plane (`~12.5 MiB` RAM)

[`sunrise-panel` v0.1.1](https://github.com/darkliro/sunrise-panel/releases/tag/v0.1.1) ships in this template (`[panel]` in `sunrise-server.toml`) as a single pure-Rust binary with **~12.5 MiB idle RSS**. It never sits in the gameplay path — if the panel is down, ticks, chat, economy and saves continue.

- **Flight Board** — status strip, KPIs, TPS/MSPT/RSS charts, Host & Disk Guardian with disk-full forecast, Server Doctor incident cards.
- **Live Console** — read-only SSR + SSE log tail (no command input route).
- **Player 360** — inventory, ender chest, armor, offline snapshot evidence and per-player context.
- **Reports Triage** — player report queues, evidence and review workflows.
- **Multi-VPS / Proxy** — fleet overview across servers, nodes and proxy topologies.
- **Managers** — native `.smod` plugins, Datapacks and Resource Packs with previews and rollback.
- **Fail-closed RBAC** — denies by default, step-up for sensitive actions, hash-chained audit log.
- **Hardened auth** — Tailscale LocalAPI `WhoIs` over the local `tailscaled` Unix socket (client headers are never trusted), loopback dev identity only with explicit `--dev`, and read-only bearer tokens hashed at rest via `sunrise-panel token issue --read-only`.

Copy [`panel.toml.example`](panel.toml.example) to `panel.toml`, set your `public_origin` / paths, and keep it bound to loopback behind Tailscale Serve:

```sh
tailscale serve --bg 8130
```

---

## 5-Minute Paper Migration

[`sunrise-plugin`](https://github.com/darkliro/sunrise-sdk-bridge/releases/tag/v0.9.2) includes **6 certified importers** — **LuckPerms, EssentialsX, WorldGuard, GriefPrevention, CoreProtect, LiteBans**.

Safety guarantees:

- **Read-only source** — the Paper directory is fingerprinted before and after; any change aborts (exit `4`).
- **Dry-run first** — scan + plan + semantic diff with zero writes.
- **SHA-256 ledger** — every staged file and promotion is hashed and recorded in `.sunrise/migrate/migration-ledger.json`.
- **Full rollback** — restore the prior target state with `sunrise-plugin migrate rollback --out <dir> <run-id>`.

Run the included helper:

```sh
./scripts/migrate-from-paper.sh --paper /srv/paper --out /srv/sunrise
```

It performs:

1. `sunrise-plugin migrate scan <paper>` (read-only inventory)
2. `sunrise-plugin migrate apply <paper> --out <sunrise> --dry-run` (preview)
3. Interactive confirmation
4. `sunrise-plugin migrate apply ... --stage <stage-dir>` then verified promotion
5. Prints the exact rollback command and ledger path

Useful flags: `--accept-unmapped-plugins` to record unmapped Paper jars with port guidance, `--yes` for non-interactive runs, `--paper` / `--out` to override paths.

The helper leaves the original Paper directory untouched and writes the migrated Sunrise tree to `--out`, including migrated worlds, `server.toml`, a suggested `sunrise-server.toml`, imported plugin stores, backups and the ledger.

---

## Repository Layout

| Path | Purpose |
| --- | --- |
| `sunrise-server.toml` | Starter SMP manifest (pinned server, bridge, 13 core plugins + panel) |
| `.github/workflows/build-server.yml` | Native GitHub Actions builder: validate, plan, build `x86_64` + `aarch64`, `SHA256SUMS`, zero-WASM check, attestation, release upload |
| `Dockerfile` / `.dockerignore` | Multi-stage BuildKit image with non-root `sunrise` user (`10001:10001`) |
| `docker-compose.yml` | One-command server + panel deployment with persisted `/data` and read-only `/opt/sunrise/resources` |
| `panel.toml.example` | Ready-to-edit `sunrise-panel v0.1.1` config |
| `scripts/migrate-from-paper.sh` | Safe interactive Paper → Sunrise migration helper |

---

## Ecosystem Links

- [sunrise-plugin-sdk `v8.2.0`](https://github.com/darkliro/sunrise-plugin-sdk/releases/tag/v8.2.0) — plugin SDK & ABI
- [sunrise-sdk-bridge `v0.9.2`](https://github.com/darkliro/sunrise-sdk-bridge/releases/tag/v0.9.2) — `sunrise-plugin` CLI, project emitter & migration tooling
- [sunrise-panel `v0.1.1`](https://github.com/darkliro/sunrise-panel/releases/tag/v0.1.1) — web/PWA control plane
- [sunrise-plugins](https://github.com/darkliro/sunrise-plugins) — 23-plugin catalog with release digests

---

## License

Template repository: [MIT](LICENSE). Individual Sunrise plugins are distributed under their own licenses (for example PolyForm Shield 1.0.0); check each plugin repository before redistribution.
