# Paper → Sunrise Migration in 3 Minutes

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
