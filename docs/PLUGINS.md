# The 43 Production Plugins & Java Equivalents

Reference catalog: [`catalog.json`](../catalog.json) (local synchronized copy of `darkliro/sunrise-plugins/catalog.json`, SDK `v8.2.0`, bridge `0.9.3`, API `0.2`). Every `.smod` is native Rust, with no WASM, pinned by version + SHA-256.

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

## Profiles

Profiles are generated from [`catalog.json`](../catalog.json):

| Profile | Plugins | Contents |
| --- | --- | --- |
| `minimal` | 6 | `vault`, `perms`, `essentials`, `worldguard`, `claims`, `moderation` — economy, protection, and moderation baseline |
| `smp-core` | 12 | `minimal` + `chat`, `tab`, `coreprotect`, `backups`, `spark`, `watchtower` — **default profile** |
| `full-43` | 43 | All Production catalog plugins (43/43 soak validated) |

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

## Command coexistence (`CommandConflictPolicy::SkipDuplicates`)

Bridge `v0.9.3` resolves the 12 collisions between `essentials`, `vault`, `moderation`, and `chat` with `CommandConflictPolicy::SkipDuplicates` (the SDK `Reject` default remains unchanged):

- `sunrise-vault` keeps `bal`/`balance`, `pay`, `eco` (`essentials` duplicates are ignored);
- `sunrise-moderation` keeps `ban`, `tempban`, `unban`, `mute`, `unmute`, `kick`;
- `sunrise-chat` keeps `msg` (`m`), `reply` (`r`), `ignore`.

Generated manifests note this policy; the 43-plugin soak enables it explicitly at runtime (`set_command_conflict_policy(CommandConflictPolicy::SkipDuplicates)`).
