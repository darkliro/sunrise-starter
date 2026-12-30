# Sunrise Starter — One-Click SMP

[![Use this template](https://img.shields.io/badge/Use%20this%20template-sunrise--starter-2ea44f?logo=github)](https://github.com/darkliro/sunrise-starter/generate)

**One-click SMP Starter Pack** for a native Rust **Sunrise** Minecraft server: plugin SDK **`v8.2.0`**, bridge **`v0.9.3`**, **43 Production plugins** pinned by SHA-256, **`sunrise-panel` v0.2.3** wired to `catalog.json`, and three ready-to-use deployment modes — **Docker Compose**, **NUC / Linux bare-metal**, or **GitHub Actions + release**.

> Zero WASM. Zero Java. Zero Rust to install on the host if you use Docker or GitHub Actions.

---

## One-click profiles

Choose a profile via `SUNRISE_PROFILE` or `--profile`:

| Profile | Plugins | Contents |
| --- | --- | --- |
| `minimal` | 6 | `vault`, `perms`, `essentials`, `worldguard`, `claims`, `moderation` — economy, protection, and moderation baseline |
| `smp-core` | 12 | `minimal` + `chat`, `tab`, `coreprotect`, `backups`, `spark`, `watchtower` — **default profile** |
| `full-43` | 43 | All Production catalog plugins (43/43 soak validated) |

Profiles are generated from [`catalog.json`](catalog.json):

```sh
# List profiles
./scripts/install-plugins.sh --list

# Generate just the manifest for a profile
SUNRISE_PROFILE=smp-core ./scripts/install-plugins.sh --out .

# Download and verify .smod files (SHA-256 + strict confinement, no symlinks/traversal)
./scripts/install-plugins.sh --profile full-43 --install --mods-dir /srv/sunrise/data/sunrise-mods

# Verify an existing installation
./scripts/install-plugins.sh --profile smp-core --verify --mods-dir /srv/sunrise/data/sunrise-mods
```

The `scripts/install-plugins.sh` script (backed by `scripts/install_plugins.py`):

- validates the catalog schema (`schema_version = 1`, SDK `v8.2.0`, bridge `0.9.3`, 43 entries for `full-43`);
- accepts only `[a-z0-9-]` IDs, semver versions, 64-character hexadecimal SHA-256 digests, and HTTPS `github.com/.../*.smod` URLs;
- derives every filename from the **validated ID only** and refuses symlinked directories/files and any path escaping `--mods-dir`;
- downloads to a temporary file inside the target directory, verifies the SHA-256 from the catalog, then atomically replaces the `.smod`;
- generates `sunrise-server.toml` (the `[[plugins]]` block) and `sunrise-mods.txt` (`mod.<id>:true`).

### Command coexistence (`CommandConflictPolicy::SkipDuplicates`)

Bridge `v0.9.3` resolves the 12 collisions between `essentials`, `vault`, `moderation`, and `chat` with `CommandConflictPolicy::SkipDuplicates` (the SDK `Reject` default remains unchanged):

- `sunrise-vault` keeps `bal`/`balance`, `pay`, `eco` (`essentials` duplicates are ignored);
- `sunrise-moderation` keeps `ban`, `tempban`, `unban`, `mute`, `unmute`, `kick`;
- `sunrise-chat` keeps `msg` (`m`), `reply` (`r`), `ignore`.

Generated manifests note this policy; the 43-plugin soak enables it explicitly at runtime (`set_command_conflict_policy(CommandConflictPolicy::SkipDuplicates)`).

---

## Deployment 1 — Docker Compose (one-click)

```sh
# Default profile: smp-core (12 plugins)
docker compose up -d

# Or pick another profile at build time
SUNRISE_PROFILE=minimal docker compose up -d
SUNRISE_PROFILE=full-43 docker compose up -d
```

The multi-stage build:

1. downloads the `sunrise-plugin` CLI verified by SHA-256;
2. generates the profile manifest and installs the verified `.smod` files into the image;
3. validates the manifest (`--validate-only`), emits the native project, and compiles `sunrise-server` (+ `sunrise-panel`);
4. enforces the zero-WASM check and `SHA256SUMS`, switches to the non-root `10001:10001` user, and uses a slim Debian runtime.

Exposed services:

- `sunrise-server` — `25565/tcp`, persistent state in `./data`, owner-supplied resources mounted read-only in `./resources`;
- `sunrise-panel` — `127.0.0.1:8130`, config mounted from [`panel.toml.example`](panel.toml.example), `catalog.json` mounted read-only.

```sh
mkdir -p data resources
# if needed on Linux: sudo chown -R 10001:10001 data
docker compose logs -f sunrise-server
docker compose logs -f sunrise-panel
```

Place your Minecraft `26.3` game files (owner-supplied) in `./resources`. The panel stays on loopback: expose it via **Tailscale Serve** (`tailscale serve --bg 8130`), never directly on the Internet.

---

## Deployment 2 — NUC / Linux bare-metal (one-click)

Prerequisites: Linux x86_64/arm64, `python3`, `curl`, and the `sunrise-server` + `sunrise-panel` binaries (from a GitHub Actions release, or `docker compose build` then copying `bin/` onto `PATH`).

```sh
# Prepare /srv/sunrise: profile, verified plugins, panel.toml, start-sunrise.sh, systemd units
SUNRISE_PROFILE=smp-core ./scripts/quickstart.sh --dir /srv/sunrise

# Full 43-plugin variant + Tailscale remote access
SUNRISE_PROFILE=full-43 ./scripts/quickstart.sh --dir /srv/sunrise --remote tailscale

# Preview without writing anything
./scripts/quickstart.sh --profile smp-core --dir /srv/sunrise --dry-run
```

`scripts/quickstart.sh` creates:

- `/srv/sunrise/sunrise-server.toml` + `catalog.json` + `sunrise-mods.txt`;
- `/srv/sunrise/data/sunrise-mods/*.smod` verified by SHA-256;
- `/srv/sunrise/panel.toml` (from `panel.toml.example`, with paths adapted);
- `/srv/sunrise/start-sunrise.sh` (starts `sunrise-panel` then `sunrise-server`);
- `/srv/sunrise/sunrise-server.service` and `sunrise-panel.service` (systemd examples ready to copy into `/etc/systemd/system/`).

Manual start:

```sh
/srv/sunrise/start-sunrise.sh
```

systemd example (the generated units already replace `__INSTALL_DIR__`):

```sh
sudo cp /srv/sunrise/sunrise-server.service /srv/sunrise/sunrise-panel.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now sunrise-server sunrise-panel
```

Read-only panel token (local, hashed at rest):

```sh
sunrise-panel token issue --read-only --name admin --config /srv/sunrise/panel.toml
```

### Free remote access

```sh
./scripts/setup-remote.sh tailscale     # private tailnet, panel via `tailscale serve --bg 8130`
./scripts/setup-remote.sh playit        # free public playit.gg tunnel (TCP/UDP 25565)
./scripts/setup-remote.sh cloudflare    # Cloudflare Tunnel (free with your own domain)
```

- **Tailscale** (recommended): install Tailscale, run `sudo tailscale up`, then `sudo tailscale serve --bg 8130`. Players connect using your tailnet IP/name on `25565`.
- **playit.gg**: create a Minecraft Java tunnel pointing to `127.0.0.1:25565`; share the address it gives you.
- **Cloudflare Tunnel**: `cloudflared tunnel login`, then a named tunnel with ingress `tcp://127.0.0.1:25565` (game) and `http://127.0.0.1:8130` (panel behind Cloudflare Access).

---

## Deployment 3 — GitHub Actions (no local Rust)

Push to `main` to validate and build the native `x86_64` / `aarch64` bundles; push a `v*` tag to attach the tarballs, `SHA256SUMS`, build provenance attestation, and release assets.

```sh
git tag v0.1.0 && git push origin v0.1.0
```

The `.github/workflows/build-server.yml` workflow validates the strict manifest, emits the project, builds `sunrise-server`/`sunrise-panel`, rejects any WASM artifact, and signs provenance.

---

## Paper → Sunrise migration in 3 minutes

`sunrise-plugin` v0.9.3 ships **6 certified importers**: **LuckPerms, EssentialsX, WorldGuard, GriefPrevention, CoreProtect, and LiteBans**.

| Paper source | Sunrise importer | Destination |
| --- | --- | --- |
| LuckPerms | `luckperms` | `sunrise-perms` (groups, inheritance, meta, nodes) |
| EssentialsX | `essentials` | `sunrise-essentials` (homes, warps, kits, players) |
| WorldGuard | `worldguard` | `sunrise-worldguard` (regions, flags) |
| GriefPrevention | `griefprevention` | `sunrise-claims` (claims, trusts) |
| CoreProtect | `coreprotect` | `sunrise-coreprotect` (block/container/entity logs) |
| LiteBans | `litebans` | `sunrise-moderation` (bans, mutes, warns, history) |

```sh
# 1) Read-only scan + dry-run + confirmation + verified promotion + SHA-256 ledger
./scripts/migrate-from-paper.sh --paper /srv/paper --out /srv/sunrise

# Non-interactive (CI / NUC): add --yes and --accept-unmapped-plugins if needed
./scripts/migrate-from-paper.sh --paper /srv/paper --out /srv/sunrise \
  --accept-unmapped-plugins --yes
```

Guarantees:

- **Read-only Paper source** — fingerprint before/after; any modification aborts (exit `4`).
- **Dry-run first** — scan + plan + semantic diff with no writes.
- **SHA-256 ledger** — every staged/promoted file is hashed into `.sunrise/migrate/migration-ledger.json`.
- **Full rollback**: `sunrise-plugin migrate rollback --out /srv/sunrise <run-id>`.

Then continue with your chosen profile:

```sh
SUNRISE_PROFILE=smp-core ./scripts/quickstart.sh --dir /srv/sunrise
```

---

## The 43 Production plugins & Java equivalents

Reference catalog: [`catalog.json`](catalog.json) (local synchronized copy of `darkliro/sunrise-plugins/catalog.json`, SDK `v8.2.0`, bridge `0.9.3`, API `0.2`). Every `.smod` is native Rust, with no WASM, pinned by version + SHA-256.

| Plugin | Category | Version | Java equivalent | What it does |
| --- | --- | --- | --- | --- |
| [`sunrise-coreprotect`](https://github.com/darkliro/sunrise-coreprotect) | logging | `0.2.0` | CoreProtect | Clean-room block, container & entity logging with rollback, restore & preview, SDK 8.2 provenance and raw NBT (CoreProtect-compatible) |
| [`sunrise-worldedit`](https://github.com/darkliro/sunrise-worldedit) | building | `0.1.0` | WorldEdit / FAWE | Clean-room world editing, selections, schematics & brushes (WorldEdit-compatible) |
| [`sunrise-worldguard`](https://github.com/darkliro/sunrise-worldguard) | protection | `0.1.0` | WorldGuard | Clean-room region protection & flags (WorldGuard-compatible) |
| [`sunrise-essentials`](https://github.com/darkliro/sunrise-essentials) | general | `0.1.0` | EssentialsX | Clean-room core server commands, homes, warps & kits (EssentialsX-compatible) |
| [`sunrise-vault`](https://github.com/darkliro/sunrise-vault) | economy | `0.1.0` | Vault | Clean-room economy & service bridge API (Vault-compatible) |
| [`sunrise-claims`](https://github.com/darkliro/sunrise-claims) | protection | `0.1.0` | GriefPrevention | Clean-room land claiming & trust management (GriefPrevention-compatible) |
| [`sunrise-tab`](https://github.com/darkliro/sunrise-tab) | ui | `0.1.0` | TAB | Clean-room tablist, header/footer & scoreboard formatting (TAB-compatible) |
| [`sunrise-multiverse`](https://github.com/darkliro/sunrise-multiverse) | world | `0.1.0` | Multiverse-Core | Clean-room multi-world management & teleportation (Multiverse-Core-compatible) |
| [`sunrise-menus`](https://github.com/darkliro/sunrise-menus) | ui | `0.1.0` | DeluxeMenus | Clean-room inventory GUI menus (DeluxeMenus-compatible) |
| [`sunrise-papi`](https://github.com/darkliro/sunrise-papi) | api | `0.1.0` | PlaceholderAPI | Clean-room placeholder expansion engine (PlaceholderAPI-compatible) |
| [`sunrise-chunky`](https://github.com/darkliro/sunrise-chunky) | world | `0.1.0` | Chunky | Clean-room chunk pre-generation (Chunky-compatible) |
| [`sunrise-perms`](https://github.com/darkliro/sunrise-perms) | permissions | `0.1.0` | LuckPerms | Clean-room permissions, groups, inheritance & meta (LuckPerms-compatible) |
| [`sunrise-moderation`](https://github.com/darkliro/sunrise-moderation) | moderation | `0.1.0` | LiteBans | Clean-room bans, tempbans, mutes, warns, kicks & history (LiteBans-compatible) |
| [`sunrise-spark`](https://github.com/darkliro/sunrise-spark) | diagnostics | `0.2.0` | spark | Clean-room TPS/MSPT diagnostics, host metrics, census hotspots, ping monitor, slow-tick alerts & admin panel (spark-compatible) |
| [`sunrise-chunkloaders`](https://github.com/darkliro/sunrise-chunkloaders) | world | `0.1.1` | Chunk Loaders | Clean-room offline & force-loaded chunk manager with WorldLoad resync, quota rollback, freeze/unfreeze & top visibility |
| [`sunrise-banitem`](https://github.com/darkliro/sunrise-banitem) | moderation | `0.2.0` | BanItem | Clean-room hot-reloadable crash-item & dupe-item guard with NBT predicates, per-action/per-world rules & admin panel |
| [`sunrise-clearlag`](https://github.com/darkliro/sunrise-clearlag) | performance | `0.2.0` | ClearLag | Clean-room adaptive budgeted entity/item cleanup with SDK 8.2 registry protection, tiered thresholds & admin panel |
| [`sunrise-backups`](https://github.com/darkliro/sunrise-backups) | operations | `0.2.0` | Backup / DriveBackupV2 | Clean-room quiesced .tar.gz world snapshots with manifest v2, checksum verification, pinning, rotation & admin panel |
| [`sunrise-chat`](https://github.com/darkliro/sunrise-chat) | chat | `0.1.0` | EssentialsChat / chat channels | Clean-room channel-based chat with rich formatting, mentions, ignore, anti-spam & moderation hooks |
| [`sunrise-watchtower`](https://github.com/darkliro/sunrise-watchtower) | management | `0.1.0` | Watchtower (SRE watchdog) | Clean-room SRE watchdog for plugin health, tick-budget overruns, graceful drain & audit alerts |
| [`sunrise-market`](https://github.com/darkliro/sunrise-market) | economy | `0.1.0` | AuctionHouse | Clean-room crash-safe auction house with escrow, atomic inventory locks & Vault economy integration |
| [`sunrise-combatlog`](https://github.com/darkliro/sunrise-combatlog) | pvp | `0.1.0` | CombatLogX | Clean-room PvP combat tagging with anti-log penalties and command, pearl & elytra restrictions |
| [`sunrise-miningworlds`](https://github.com/darkliro/sunrise-miningworlds) | worldgen | `0.1.0` | MineReset / mining worlds | Clean-room scheduled mining world provisioning, safe evacuation, seed rotation & audited resets |
| [`sunrise-discord`](https://github.com/darkliro/sunrise-plugins) | chat | `0.1.0` | DiscordSRV | Bidirectional Discord chat bridge with alerts, staff console and account linking |
| [`sunrise-clans`](https://github.com/darkliro/sunrise-plugins) | social | `0.1.0` | SimpleClans / Lands | Clans with roles, clan chat, allies, rivals and a shared clan bank |
| [`sunrise-friends`](https://github.com/darkliro/sunrise-plugins) | social | `0.1.0` | Friend/party plugins | Friend requests, online status and cooldown-limited friend teleports |
| [`sunrise-mail`](https://github.com/darkliro/sunrise-plugins) | social | `0.1.0` | EssentialsX Mail / offline mail | Offline player mail inbox and periodic server announcements |
| [`sunrise-voting`](https://github.com/darkliro/sunrise-plugins) | economy | `0.1.0` | NuVotifier | NuVotifier-compatible vote intake with HMAC verification, rewards, streaks and vote parties |
| [`sunrise-skills`](https://github.com/darkliro/sunrise-plugins) | gameplay | `0.1.0` | mcMMO / AuraSkills | RPG skills with XP curves, levels, active and passive perks, /skills and /mctop |
| [`sunrise-jobs`](https://github.com/darkliro/sunrise-plugins) | economy | `0.1.0` | Jobs Reborn | Jobs with payouts, job levels and anti-farm rate limits for Miner, Woodcutter, Hunter, Farmer and Builder |
| [`sunrise-crates`](https://github.com/darkliro/sunrise-plugins) | economy | `0.1.0` | CrazyCrates / ExcellentCrates | Virtual and physical keys, weighted loot crates, preview, broadcast announcements and open history |
| [`sunrise-quests`](https://github.com/darkliro/sunrise-plugins) | gameplay | `0.1.0` | Quests | Daily and weekly quests for break, kill, craft and visit objectives with rewards |
| [`sunrise-chestshop`](https://github.com/darkliro/sunrise-plugins) | economy | `0.1.0` | ChestShop / QuickShop | Player-to-player chest shops with prices, stock, owner protection, tax and /shop |
| [`sunrise-rtp`](https://github.com/darkliro/sunrise-plugins) | gameplay | `0.1.0` | RandomTeleport / RTP | Safe random teleport with configurable radius, world border, biome filters, cooldown, cost and /rtp |
| [`sunrise-graves`](https://github.com/darkliro/sunrise-plugins) | gameplay | `0.1.0` | Graves / DeathChest | Secure death graves with expiry timer, owner/unlock key access, item recovery and /grave |
| [`sunrise-backpacks`](https://github.com/darkliro/sunrise-plugins) | gameplay | `0.1.0` | Backpacks | Persistent permission-sized backpacks with item stacking, slot limits, persistence and /bp |
| [`sunrise-sleep`](https://github.com/darkliro/sunrise-plugins) | gameplay | `0.1.0` | Sleep percentage (SleepMost) | Configurable sleep percentage with world filtering, AFK exclusion, broadcast messages and night skip |
| [`sunrise-holograms`](https://github.com/darkliro/sunrise-plugins) | decoration | `0.1.0` | DecentHolograms / HolographicDisplays | Persistent multi-line and paginated holograms with placeholder support, world coordinates and /holo |
| [`sunrise-npcs`](https://github.com/darkliro/sunrise-plugins) | decoration | `0.1.0` | Citizens | Interactive NPCs with skin and pose metadata, dialogue lines, click-to-run commands and /npc |
| [`sunrise-tickets`](https://github.com/darkliro/sunrise-plugins) | management | `0.1.0` | TicketManager / helpdesk tickets | In-game support tickets with staff triage priority, status workflow and panel snapshot export |
| [`sunrise-webmap`](https://github.com/darkliro/sunrise-plugins) | world | `0.1.0` | Dynmap / BlueMap | Per-world tile index, named markers, vanish-aware player pins and /webmap with panel export |
| [`sunrise-anticheat`](https://github.com/darkliro/sunrise-plugins) | moderation | `0.1.0` | GrimAC / Matrix / Vulcan | Deterministic movement and combat checks with VL decay, staff alerts, progressive actions and /ac |
| [`sunrise-customitems`](https://github.com/darkliro/sunrise-plugins) | gameplay | `0.1.0` | ItemsAdder / MMOItems | Namespaced custom item and block registry with recipes, deterministic pack manifest SHA-256 and /citem |

### Real 43-plugin soak numbers (`v0.9.3`)

Test `tests/soak_43_plugins.rs`: all **43/43** plugins loaded simultaneously in a single `BridgeRuntime`, 220 ticks, then a hard crash (drop without graceful shutdown) and a full reload of all 43 plugins.

| Metric | 220-tick soak | Post-crash reload, 20 ticks | Target |
| --- | --- | --- | --- |
| Active plugins | **43 / 43** | **43 / 43** | 43 / 43 |
| Tick latency `p50` | **1.34 ms** (`1.3399`) | 0.86 ms | < 50 ms |
| Tick latency `p95` | 1.76 ms | 1.26 ms | < 50 ms |
| Tick latency `p99` | **2.04 ms** (`2.0405`) | 1.76 ms | < 50 ms |
| Tick latency `max` | 2.85 ms | — | < 50 ms |
| Lost events | **0** | **0** | 0 |
| Isolated panics | **0** | **0** | 0 |

Command collisions: **12 detected, 0 blocking**, resolved by `CommandConflictPolicy::SkipDuplicates`. Shared services verified by `Arc` identity: `VaultRegistry`, `PermsService`, `PapiService`, `ModerationService`, `CoreProtectService`.

---

## `sunrise-panel` v0.2.3 — zero-tax control plane

`sunrise-panel` is bundled (`[panel]` in `sunrise-server.toml`) and configured via [`panel.toml.example`](panel.toml.example):

- **Flight Board**: status, KPIs, TPS/MSPT/RSS, Host & Disk Guardian, Server Doctor.
- **Live Console**: SSR + read-only SSE, commands audited via typed routes.
- **Player 360**, **Reports Triage**, **Multi-VPS / Proxy**, **Chunks**.
- **Plugins**: 43-plugin catalog, one-click `catalog.json` installer with SHA-256 verification and mods-folder confinement.
- **Plugin snapshots**: 24 plugins (including backups, moderation, watchtower, spark, tickets, webmap, anticheat) rendered read-only.
- **Fail-closed auth**: Tailscale LocalAPI `WhoIs` only (local Unix socket), explicit loopback `--dev`, bearer tokens hashed at rest (`sunrise-panel token issue --read-only`).

`panel.toml.example` points to `catalog.json` (`plugin_catalog_path = "catalog.json"`) and declares the `smp-main` server under `[[servers]]`. Keep `bind = "127.0.0.1:8130"` and expose it via Tailscale Serve.

---

## `sunrise-plugin` CLI (local validation)

The published CLI v0.9.1 (used by Docker/CI) already validates the 43-plugin `v0.9.3` manifests:

```sh
sunrise-plugin server-build sunrise-server.toml --validate-only
sunrise-plugin server-build sunrise-server.toml --plan --relock
```

The manifest pins bridge `0.9.3` (`source = "git"`, commit `c0b34025ceb3f600b7d53963fe9b15e48b016afa`, source archive SHA-256 `9bc08a7f0022ffb7f5898d020c4505520495ac4e4c9dd091334621a186ee0cd5`). Replace `security.signers` with your trusted release signing keys before production.

---

## Starter checks

```sh
bash -n scripts/*.sh
python3 -c "import tomllib, pathlib; [tomllib.loads(pathlib.Path(f).read_text()) for f in ('sunrise-server.toml','panel.toml.example')]"
python3 -c "import yaml; yaml.safe_load(open('docker-compose.yml'))"
./scripts/install-plugins.sh --profile smp-core --dry-run
sunrise-plugin server-build sunrise-server.toml --validate-only
```

---

## Repository layout

| Path | Purpose |
| --- | --- |
| `catalog.json` | Pinned catalog of the 43 Production plugins (SDK `v8.2.0`, bridge `0.9.3`) |
| `sunrise-server.toml` | Default `full-43` manifest (server, bridge `0.9.3`, panel `0.2.3`, 43 plugins) |
| `panel.toml.example` | `sunrise-panel v0.2.3` configuration pointing to `catalog.json` |
| `scripts/install-plugins.sh` | Per-profile manifest generation + SHA-256 verified installation |
| `scripts/install_plugins.py` | Strict catalog validation + confinement/anti-symlink + atomic downloads |
| `scripts/quickstart.sh` | One-click NUC/Linux bare-metal install + server/panel launch |
| `scripts/setup-remote.sh` | Tailscale / playit.gg / Cloudflare Tunnel |
| `scripts/entrypoint.sh` | Seeds the profile plugins into the Docker volume |
| `scripts/migrate-from-paper.sh` | Safe Paper migration (scan, dry-run, staging, ledger, rollback) |
| `scripts/sunrise-server.service.example` | Server systemd unit |
| `scripts/sunrise-panel.service.example` | Panel systemd unit |
| `Dockerfile` / `docker-compose.yml` | Multi-stage build + one-click server + panel deployment |
| `.github/workflows/build-server.yml` | GitHub Actions native `x86_64` + `aarch64` build, attestation, release |
| `sunrise-mods.txt` | `mod.<id>:true` enablement list for the `full-43` profile |

---

## Ecosystem

- [sunrise-plugin-sdk `v8.2.0`](https://github.com/darkliro/sunrise-plugin-sdk/releases/tag/v8.2.0) — plugin SDK & ABI
- [sunrise-sdk-bridge `v0.9.3`](https://github.com/darkliro/sunrise-sdk-bridge/tree/v0.9.3) — runtime bridge + `sunrise-plugin` CLI
- [sunrise-panel `v0.2.3`](https://github.com/darkliro/sunrise-panel/releases/tag/v0.2.3) — web/PWA control plane
- [sunrise-plugins](https://github.com/darkliro/sunrise-plugins) — 43-plugin catalog & digests
- [43-plugin soak](https://github.com/darkliro/sunrise-sdk-bridge/blob/main/docs/SOAK_43_PLUGINS.md) — full report

## License

Template: [MIT](LICENSE). Each Sunrise plugin keeps its own license (for example PolyForm Shield 1.0.0); check it before redistribution.
