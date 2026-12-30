# Sunrise Starter — One-Click SMP

[![Use this template](https://img.shields.io/badge/Use%20this%20template-sunrise--starter-2ea44f?logo=github)](https://github.com/darkliro/sunrise-starter/generate)

**One-click SMP starter pack** for a native Rust **Sunrise** Minecraft server: plugin SDK **`v8.2.0`**, bridge **`v0.9.3`**, **43 Production plugins** pinned by SHA-256, and **`sunrise-panel` v0.2.3** wired to `catalog.json`.

> Zero WASM. Zero Java. Zero Rust to install on the host if you use Docker or GitHub Actions.

## Option 1 — One-line install

```sh
curl -fsSL https://raw.githubusercontent.com/darkliro/sunrise-starter/main/install.sh | bash
```

Interactive mode asks only two questions (press Enter to accept defaults):

1. **Profile**: `smp-core` (12 plugins, recommended), `minimal` (6), or `full-43` (43)
2. **Access**: Local / LAN, Public free (playit.gg), or Private (Tailscale)

Non-interactive flags: `--yes`, `--dry-run`, `--profile minimal|smp-core|full-43`, `--access local|playit|tailscale`, `--dir <path>`.

Local usage: `./install.sh --dry-run --yes`

When ready:

- **Minecraft server:** `localhost:25565`
- **Web Panel:** `http://localhost:8080`

## Option 2 — Docker

```sh
git clone https://github.com/darkliro/sunrise-starter.git && cd sunrise-starter && docker compose up -d
```

Pick a profile at build time with `SUNRISE_PROFILE=minimal` or `SUNRISE_PROFILE=full-43`. Place owner-supplied Minecraft `26.3` game files in `./resources`.

## Option 3 — Pterodactyl / Pelican

Import [`pterodactyl/egg-sunrise-smp.json`](pterodactyl/egg-sunrise-smp.json) as a Pterodactyl / Pelican v2 egg, then create a server. Set the `SUNRISE_PROFILE` variable to `smp-core` (default), `minimal`, or `full-43`.

## Profiles

| Profile | Plugins | Contents |
| --- | --- | --- |
| `minimal` | 6 | `vault`, `perms`, `essentials`, `worldguard`, `claims`, `moderation` |
| `smp-core` | 12 | `minimal` + `chat`, `tab`, `coreprotect`, `backups`, `spark`, `watchtower` — **default** |
| `full-43` | 43 | All Production catalog plugins (43/43 soak validated) |

## Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/darkliro/sunrise-starter/main/uninstall.sh | bash
```

Pass `--keep-data` to preserve world and plugin data under `~/sunrise/data`, or `--dry-run` to preview what will be removed.

## Documentation

- [`docs/PLUGINS.md`](docs/PLUGINS.md) — the 43 Production plugins, profiles, and Java equivalents
- [`docs/MIGRATION.md`](docs/MIGRATION.md) — migrate from Paper in 3 minutes
- [`docs/ADVANCED.md`](docs/ADVANCED.md) — bare-metal NUC, systemd, remote access, panel, CLI, and soak benchmarks

## Repository layout

| Path | Purpose |
| --- | --- |
| `install.sh` | One-line interactive installer |
| `catalog.json` | Pinned catalog of the 43 Production plugins (SDK `v8.2.0`, bridge `0.9.3`) |
| `sunrise-server.toml` | Default `full-43` manifest (server, bridge `0.9.3`, panel `0.2.3`, 43 plugins) |
| `panel.toml.example` | `sunrise-panel v0.2.3` configuration pointing to `catalog.json` |
| `scripts/install-plugins.sh` | Per-profile manifest generation + SHA-256 verified installation |
| `scripts/install_plugins.py` | Strict catalog validation + confinement/anti-symlink + atomic downloads |
| `scripts/quickstart.sh` | One-click bare-metal install + server/panel launch |
| `scripts/setup-remote.sh` | Tailscale / playit.gg / Cloudflare Tunnel |
| `scripts/migrate-from-paper.sh` | Safe Paper migration (scan, dry-run, staging, ledger, rollback) |
| `pterodactyl/egg-sunrise-smp.json` | Pterodactyl / Pelican v2 egg |
| `Dockerfile` / `docker-compose.yml` | Multi-stage build + one-click server + panel deployment |
| `.github/workflows/build-server.yml` | GitHub Actions native `x86_64` + `aarch64` build, attestation, release |

## Ecosystem

- [sunrise-plugin-sdk `v8.2.0`](https://github.com/darkliro/sunrise-plugin-sdk/releases/tag/v8.2.0) — plugin SDK & ABI
- [sunrise-sdk-bridge `v0.9.3`](https://github.com/darkliro/sunrise-sdk-bridge/tree/v0.9.3) — runtime bridge + `sunrise-plugin` CLI
- [sunrise-panel `v0.2.3`](https://github.com/darkliro/sunrise-panel/releases/tag/v0.2.3) — web/PWA control plane
- [sunrise-plugins](https://github.com/darkliro/sunrise-plugins) — 43-plugin catalog & digests
- [43-plugin soak](https://github.com/darkliro/sunrise-sdk-bridge/blob/main/docs/SOAK_43_PLUGINS.md) — full report

## License

Template: [MIT](LICENSE). Each Sunrise plugin keeps its own license (for example PolyForm Shield 1.0.0); check it before redistribution.
