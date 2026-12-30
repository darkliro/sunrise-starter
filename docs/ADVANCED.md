# Advanced Deployment & Operations

## NUC / Linux bare-metal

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

## Remote access

```sh
./scripts/setup-remote.sh tailscale     # private tailnet, panel via `tailscale serve --bg 8130`
./scripts/setup-remote.sh playit        # free public playit.gg tunnel (TCP/UDP 25565)
./scripts/setup-remote.sh cloudflare    # Cloudflare Tunnel (free with your own domain)
```

- **Tailscale** (recommended): install Tailscale, run `sudo tailscale up`, then `sudo tailscale serve --bg 8130`. Players connect using your tailnet IP/name on `25565`.
- **playit.gg**: create a Minecraft Java tunnel pointing to `127.0.0.1:25565`; share the address it gives you.
- **Cloudflare Tunnel**: `cloudflared tunnel login`, then a named tunnel with ingress `tcp://127.0.0.1:25565` (game) and `http://127.0.0.1:8130` (panel behind Cloudflare Access).

## GitHub Actions build

Push to `main` to validate and build the native `x86_64` / `aarch64` bundles; push a `v*` tag to attach the tarballs, `SHA256SUMS`, build provenance attestation, and release assets.

```sh
git tag v0.1.0 && git push origin v0.1.0
```

The `.github/workflows/build-server.yml` workflow validates the strict manifest, emits the project, builds `sunrise-server`/`sunrise-panel`, rejects any WASM artifact, and signs provenance.

## Docker Compose details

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

Services:

- `sunrise-server` — `25565/tcp`, persistent state in `./data`, owner-supplied resources mounted read-only in `./resources`;
- `sunrise-panel` — `127.0.0.1:8130`, config mounted from [`panel.toml.example`](../panel.toml.example), `catalog.json` mounted read-only.

```sh
mkdir -p data resources
# if needed on Linux: sudo chown -R 10001:10001 data
docker compose logs -f sunrise-server
docker compose logs -f sunrise-panel
```

Place your Minecraft `26.3` game files (owner-supplied) in `./resources`. The panel stays on loopback: expose it via **Tailscale Serve** (`tailscale serve --bg 8130`), never directly on the Internet.

## `sunrise-panel` v0.2.3 — zero-tax control plane

`sunrise-panel` is bundled (`[panel]` in `sunrise-server.toml`) and configured via [`panel.toml.example`](../panel.toml.example):

- **Flight Board**: status, KPIs, TPS/MSPT/RSS, Host & Disk Guardian, Server Doctor.
- **Live Console**: SSR + read-only SSE, commands audited via typed routes.
- **Player 360**, **Reports Triage**, **Multi-VPS / Proxy**, **Chunks**.
- **Plugins**: 43-plugin catalog, one-click `catalog.json` installer with SHA-256 verification and mods-folder confinement.
- **Plugin snapshots**: 24 plugins (including backups, moderation, watchtower, spark, tickets, webmap, anticheat) rendered read-only.
- **Fail-closed auth**: Tailscale LocalAPI `WhoIs` only (local Unix socket), explicit loopback `--dev`, bearer tokens hashed at rest (`sunrise-panel token issue --read-only`).

`panel.toml.example` points to `catalog.json` (`plugin_catalog_path = "catalog.json"`) and declares the `smp-main` server under `[[servers]]`. Keep `bind = "127.0.0.1:8130"` and expose it via Tailscale Serve.

## `sunrise-plugin` CLI (local validation)

The published CLI v0.9.1 (used by Docker/CI) already validates the 43-plugin `v0.9.3` manifests:

```sh
sunrise-plugin server-build sunrise-server.toml --validate-only
sunrise-plugin server-build sunrise-server.toml --plan --relock
```

The manifest pins bridge `0.9.3` (`source = "git"`, commit `c0b34025ceb3f600b7d53963fe9b15e48b016afa`, source archive SHA-256 `9bc08a7f0022ffb7f5898d020c4505520495ac4e4c9dd091334621a186ee0cd5`). Replace `security.signers` with your trusted release signing keys before production.

## Real 43-plugin soak numbers (`v0.9.3`)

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

## Starter checks

```sh
bash -n install.sh scripts/*.sh
python3 -c "import tomllib, pathlib; [tomllib.loads(pathlib.Path(f).read_text()) for f in ('sunrise-server.toml','panel.toml.example')]"
python3 -c "import yaml; yaml.safe_load(open('docker-compose.yml'))"
python3 -m json.tool pterodactyl/egg-sunrise-smp.json >/dev/null
./scripts/install-plugins.sh --profile smp-core --dry-run
bash install.sh --dry-run --yes
sunrise-plugin server-build sunrise-server.toml --validate-only
```
