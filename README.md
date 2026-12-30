# Sunrise Starter — SMP 1-clic

[![Use this template](https://img.shields.io/badge/Use%20this%20template-sunrise--starter-2ea44f?logo=github)](https://github.com/darkliro/sunrise-starter/generate)

**Starter Pack SMP 1-clic** pour un serveur Minecraft **Sunrise** natif en Rust : SDK plugins **`v8.2.0`**, bridge **`v0.9.3`**, **43 plugins Production** épinglés par SHA-256, **`sunrise-panel` v0.2.3** branché sur `catalog.json`, et trois modes de déploiement prêts à l'emploi — **Docker Compose**, **NUC / Linux bare-metal**, ou **GitHub Actions + release**.

> Zéro WASM. Zéro Java. Zéro Rust à installer sur l'hôte si vous passez par Docker ou GitHub Actions.

---

## Profils 1-clic

Choisissez un profil via `SUNRISE_PROFILE` ou `--profile` :

| Profil | Plugins | Contenu |
| --- | --- | --- |
| `minimal` | 6 | `vault`, `perms`, `essentials`, `worldguard`, `claims`, `moderation` — base économique + protection + modération |
| `smp-core` | 12 | `minimal` + `chat`, `tab`, `coreprotect`, `backups`, `spark`, `watchtower` — **profil par défaut** |
| `full-43` | 43 | Tous les plugins Production du catalogue (soak 43/43 validé) |

Les profils sont générés depuis [`catalog.json`](catalog.json) :

```sh
# Voir les profils
./scripts/install-plugins.sh --list

# Générer uniquement le manifeste pour un profil
SUNRISE_PROFILE=smp-core ./scripts/install-plugins.sh --out .

# Télécharger et vérifier les .smod (SHA-256 + confinement strict, aucun symlink/traversal)
./scripts/install-plugins.sh --profile full-43 --install --mods-dir /srv/sunrise/data/sunrise-mods

# Vérifier une installation existante
./scripts/install-plugins.sh --profile smp-core --verify --mods-dir /srv/sunrise/data/sunrise-mods
```

Le script `scripts/install-plugins.sh` (moteur `scripts/install_plugins.py`) :

- valide le schéma du catalogue (`schema_version = 1`, SDK `v8.2.0`, bridge `0.9.3`, 43 entrées pour `full-43`) ;
- n'accepte que des IDs `[a-z0-9-]`, des versions semver, des SHA-256 hexadécimaux 64 caractères et des URLs HTTPS `github.com/.../*.smod` ;
- dérive tous les noms de fichiers du **ID validé uniquement**, refuse les répertoires/fichiers symlinks et toute sortie du dossier `--mods-dir` ;
- télécharge dans un fichier temporaire du dossier cible, vérifie le SHA-256 du catalogue, puis remplace atomiquement le `.smod` ;
- génère `sunrise-server.toml` (bloc `[[plugins]]`) et `sunrise-mods.txt` (`mod.<id>:true`).

### Cohabitation des commandes (`CommandConflictPolicy::SkipDuplicates`)

Le bridge `v0.9.3` résout les 12 collisions entre `essentials`, `vault`, `moderation` et `chat` avec `CommandConflictPolicy::SkipDuplicates` (le défaut SDK `Reject` reste inchangé) :

- `sunrise-vault` conserve `bal`/`balance`, `pay`, `eco` (doublons `essentials` ignorés) ;
- `sunrise-moderation` conserve `ban`, `tempban`, `unban`, `mute`, `unmute`, `kick` ;
- `sunrise-chat` conserve `msg` (`m`), `reply` (`r`), `ignore`.

Les manifestes générés rappellent cette politique ; le soak 43 plugins l'active explicitement côté runtime (`set_command_conflict_policy(CommandConflictPolicy::SkipDuplicates)`).

---

## Déploiement 1 — Docker Compose (1 clic)

```sh
# Profil par défaut : smp-core (12 plugins)
docker compose up -d

# Ou un autre profil au build
SUNRISE_PROFILE=minimal docker compose up -d
SUNRISE_PROFILE=full-43 docker compose up -d
```

Le build multi-stage :

1. télécharge le CLI `sunrise-plugin` vérifié par SHA-256 ;
2. génère le manifeste du profil et installe les `.smod` vérifiés dans l'image ;
3. valide le manifeste (`--validate-only`), émet le projet natif et compile `sunrise-server` (+ `sunrise-panel`) ;
4. applique le contrôle zéro-WASM, les `SHA256SUMS`, l'utilisateur non-root `10001:10001` et un runtime Debian slim.

Services exposés :

- `sunrise-server` — `25565/tcp`, état persistant dans `./data`, ressources propriétaires en lecture seule dans `./resources` ;
- `sunrise-panel` — `127.0.0.1:8130`, config montée depuis [`panel.toml.example`](panel.toml.example), catalogue `catalog.json` monté en lecture seule.

```sh
mkdir -p data resources
# si nécessaire sur Linux : sudo chown -R 10001:10001 data
docker compose logs -f sunrise-server
docker compose logs -f sunrise-panel
```

Placez vos fichiers de jeu Minecraft `26.3` (owner-supplied) dans `./resources`. Le panneau reste sur loopback : exposez-le via **Tailscale Serve** (`tailscale serve --bg 8130`), jamais directement sur Internet.

---

## Déploiement 2 — NUC / Linux bare-metal (1 clic)

Prérequis : Linux x86_64/arm64, `python3`, `curl`, et les binaires `sunrise-server` + `sunrise-panel` (release GitHub Actions ou `docker compose build` puis copie de `bin/` sur `PATH`).

```sh
# Prépare /srv/sunrise : profil, plugins vérifiés, panel.toml, start-sunrise.sh, units systemd
SUNRISE_PROFILE=smp-core ./scripts/quickstart.sh --dir /srv/sunrise

# Variante complète 43 plugins + accès distant Tailscale
SUNRISE_PROFILE=full-43 ./scripts/quickstart.sh --dir /srv/sunrise --remote tailscale

# Prévisualiser sans rien écrire
./scripts/quickstart.sh --profile smp-core --dir /srv/sunrise --dry-run
```

`scripts/quickstart.sh` crée :

- `/srv/sunrise/sunrise-server.toml` + `catalog.json` + `sunrise-mods.txt` ;
- `/srv/sunrise/data/sunrise-mods/*.smod` vérifiés SHA-256 ;
- `/srv/sunrise/panel.toml` (depuis `panel.toml.example`, chemins adaptés) ;
- `/srv/sunrise/start-sunrise.sh` (lance `sunrise-panel` puis `sunrise-server`) ;
- `/srv/sunrise/sunrise-server.service` et `sunrise-panel.service` (exemples systemd prêts à copier dans `/etc/systemd/system/`).

Démarrage manuel :

```sh
/srv/sunrise/start-sunrise.sh
```

Exemple systemd (les units générées remplacent déjà `__INSTALL_DIR__`) :

```sh
sudo cp /srv/sunrise/sunrise-server.service /srv/sunrise/sunrise-panel.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now sunrise-server sunrise-panel
```

Jeton panel en lecture seule (local, hashé au repos) :

```sh
sunrise-panel token issue --read-only --name admin --config /srv/sunrise/panel.toml
```

### Accès distant gratuit

```sh
./scripts/setup-remote.sh tailscale     # tailnet privé, panneau via `tailscale serve --bg 8130`
./scripts/setup-remote.sh playit        # tunnel public gratuit playit.gg (TCP/UDP 25565)
./scripts/setup-remote.sh cloudflare    # Cloudflare Tunnel (gratuit avec votre domaine)
```

- **Tailscale** (recommandé) : installez Tailscale, `sudo tailscale up`, puis `sudo tailscale serve --bg 8130`. Les joueurs utilisent votre IP/nom tailnet sur `25565`.
- **playit.gg** : créez un tunnel Minecraft Java pointant vers `127.0.0.1:25565` ; partagez l'adresse fournie.
- **Cloudflare Tunnel** : `cloudflared tunnel login`, tunnel nommé avec ingress `tcp://127.0.0.1:25565` (jeu) et `http://127.0.0.1:8130` (panneau derrière Cloudflare Access).

---

## Déploiement 3 — GitHub Actions (zéro Rust local)

Poussez sur `main` pour valider et compiler les bundles natifs `x86_64` / `aarch64` ; poussez un tag `v*` pour attacher les tarballs, `SHA256SUMS`, l'attestation de provenance et les assets de release.

```sh
git tag v0.1.0 && git push origin v0.1.0
```

Le workflow `.github/workflows/build-server.yml` vérifie le manifeste strict, émet le projet, compile `sunrise-server`/`sunrise-panel`, refuse tout artefact WASM et signe la provenance.

---

## Migration Paper → Sunrise en 3 minutes

`sunrise-plugin` v0.9.3 embarque **6 importeurs certifiés** : **LuckPerms, EssentialsX, WorldGuard, GriefPrevention, CoreProtect et LiteBans**.

| Source Paper | Importeur Sunrise | Destination |
| --- | --- | --- |
| LuckPerms | `luckperms` | `sunrise-perms` (groupes, héritage, méta, nœuds) |
| EssentialsX | `essentials` | `sunrise-essentials` (homes, warps, kits, joueurs) |
| WorldGuard | `worldguard` | `sunrise-worldguard` (régions, flags) |
| GriefPrevention | `griefprevention` | `sunrise-claims` (claims, trusts) |
| CoreProtect | `coreprotect` | `sunrise-coreprotect` (logs blocs/conteneurs/entités) |
| LiteBans | `litebans` | `sunrise-moderation` (bans, mutes, warns, historique) |

```sh
# 1) Scan lecture seule + dry-run + confirmation + promotion vérifiée + ledger SHA-256
./scripts/migrate-from-paper.sh --paper /srv/paper --out /srv/sunrise

# Non interactif (CI / NUC) : ajoute --yes et --accept-unmapped-plugins si besoin
./scripts/migrate-from-paper.sh --paper /srv/paper --out /srv/sunrise \
  --accept-unmapped-plugins --yes
```

Garanties :

- **Source Paper en lecture seule** — empreinte avant/après ; toute modification annule (exit `4`).
- **Dry-run d'abord** — scan + plan + diff sémantique sans écriture.
- **Ledger SHA-256** — chaque fichier stagé/promu est haché dans `.sunrise/migrate/migration-ledger.json`.
- **Rollback complet** : `sunrise-plugin migrate rollback --out /srv/sunrise <run-id>`.

Enchaînez ensuite avec le profil souhaité :

```sh
SUNRISE_PROFILE=smp-core ./scripts/quickstart.sh --dir /srv/sunrise
```

---

## Les 43 plugins Production & équivalents Java

Catalogue de référence : [`catalog.json`](catalog.json) (copie locale synchronisée de `darkliro/sunrise-plugins/catalog.json`, SDK `v8.2.0`, bridge `0.9.3`, API `0.2`). Chaque `.smod` est natif Rust, sans WASM, épinglé par version + SHA-256.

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

### Chiffres réels du soak 43 plugins (`v0.9.3`)

Test `tests/soak_43_plugins.rs` : les **43/43** plugins chargés simultanément dans un seul `BridgeRuntime`, 220 ticks, puis crash brutal (drop sans arrêt propre) et rechargement complet des 43 plugins.

| Métrique | Soak 220 ticks | Rechargement post-crash 20 ticks | Cible |
| --- | --- | --- | --- |
| Plugins actifs | **43 / 43** | **43 / 43** | 43 / 43 |
| Tick latency `p50` | **1,34 ms** (`1.3399`) | 0,86 ms | < 50 ms |
| Tick latency `p95` | 1,76 ms | 1,26 ms | < 50 ms |
| Tick latency `p99` | **2,04 ms** (`2.0405`) | 1,76 ms | < 50 ms |
| Tick latency `max` | 2,85 ms | — | < 50 ms |
| Événements perdus | **0** | **0** | 0 |
| Panics isolés | **0** | **0** | 0 |

Collisions de commandes : **12 détectées, 0 bloquante**, résolues par `CommandConflictPolicy::SkipDuplicates`. Services partagés vérifiés par identité `Arc` : `VaultRegistry`, `PermsService`, `PapiService`, `ModerationService`, `CoreProtectService`.

---

## `sunrise-panel` v0.2.3 — plan de contrôle zéro-taxe

`sunrise-panel` est inclus (`[panel]` dans `sunrise-server.toml`) et configuré par [`panel.toml.example`](panel.toml.example) :

- **Flight Board** : statut, KPIs, TPS/MSPT/RSS, Host & Disk Guardian, Server Doctor.
- **Live Console** : SSR + SSE en lecture seule, commandes auditée via routes typées.
- **Player 360**, **Reports Triage**, **Multi-VPS / Proxy**, **Chunks**.
- **Plugins** : catalogue 43 plugins, installateur 1-clic `catalog.json` avec vérification SHA-256 et confinement du dossier mods.
- **Snapshots plugins** : 24 plugins (dont backups, moderation, watchtower, spark, tickets, webmap, anticheat) rendus en lecture seule.
- **Auth fail-closed** : Tailscale LocalAPI `WhoIs` uniquement (socket Unix local), loopback `--dev` explicite, tokens bearer hashés au repos (`sunrise-panel token issue --read-only`).

`panel.toml.example` pointe vers `catalog.json` (`plugin_catalog_path = "catalog.json"`) et déclare le serveur `smp-main` en `[[servers]]`. Gardez `bind = "127.0.0.1:8130"` et exposez via Tailscale Serve.

---

## `sunrise-plugin` CLI (validation locale)

Le CLI publié v0.9.1 (utilisé par Docker/CI) valide déjà les manifestes 43 plugins `v0.9.3` :

```sh
sunrise-plugin server-build sunrise-server.toml --validate-only
sunrise-plugin server-build sunrise-server.toml --plan --relock
```

Le manifeste épingle le bridge `0.9.3` (`source = "git"`, commit `c0b34025ceb3f600b7d53963fe9b15e48b016afa`, SHA-256 d'archive source `9bc08a7f0022ffb7f5898d020c4505520495ac4e4c9dd091334621a186ee0cd5`). Remplacez `security.signers` par vos clés de signature de release de confiance avant production.

---

## Vérifications du Starter

```sh
bash -n scripts/*.sh
python3 -c "import tomllib, pathlib; [tomllib.loads(pathlib.Path(f).read_text()) for f in ('sunrise-server.toml','panel.toml.example')]"
python3 -c "import yaml; yaml.safe_load(open('docker-compose.yml'))"
./scripts/install-plugins.sh --profile smp-core --dry-run
sunrise-plugin server-build sunrise-server.toml --validate-only
```

---

## Layout du dépôt

| Chemin | Rôle |
| --- | --- |
| `catalog.json` | Catalogue épinglé des 43 plugins Production (SDK `v8.2.0`, bridge `0.9.3`) |
| `sunrise-server.toml` | Manifeste par défaut `full-43` (serveur, bridge `0.9.3`, panel `0.2.3`, 43 plugins) |
| `panel.toml.example` | Configuration `sunrise-panel v0.2.3` pointant vers `catalog.json` |
| `scripts/install-plugins.sh` | Génération de manifeste par profil + installation SHA-256 vérifiée |
| `scripts/install_plugins.py` | Validation stricte catalogue + confinement/anti-symlink + téléchargements atomiques |
| `scripts/quickstart.sh` | Installation NUC/Linux bare-metal 1 clic + lancement serveur/panel |
| `scripts/setup-remote.sh` | Tailscale / playit.gg / Cloudflare Tunnel |
| `scripts/entrypoint.sh` | Amorçage des plugins du profil dans le volume Docker |
| `scripts/migrate-from-paper.sh` | Migration Paper sûre (scan, dry-run, staging, ledger, rollback) |
| `scripts/sunrise-server.service.example` | Unité systemd serveur |
| `scripts/sunrise-panel.service.example` | Unité systemd panneau |
| `Dockerfile` / `docker-compose.yml` | Build multi-stage + déploiement 1 clic serveur + panel |
| `.github/workflows/build-server.yml` | Build natif GitHub Actions `x86_64` + `aarch64`, attestation, release |
| `sunrise-mods.txt` | Liste d'activation `mod.<id>:true` du profil `full-43` |

---

## Écosystème

- [sunrise-plugin-sdk `v8.2.0`](https://github.com/darkliro/sunrise-plugin-sdk/releases/tag/v8.2.0) — SDK & ABI plugins
- [sunrise-sdk-bridge `v0.9.3`](https://github.com/darkliro/sunrise-sdk-bridge/tree/v0.9.3) — bridge runtime + CLI `sunrise-plugin`
- [sunrise-panel `v0.2.3`](https://github.com/darkliro/sunrise-panel/releases/tag/v0.2.3) — plan de contrôle web/PWA
- [sunrise-plugins](https://github.com/darkliro/sunrise-plugins) — catalogue 43 plugins & digests
- [Soak 43 plugins](https://github.com/darkliro/sunrise-sdk-bridge/blob/main/docs/SOAK_43_PLUGINS.md) — rapport complet

## Licence

Template : [MIT](LICENSE). Chaque plugin Sunrise conserve sa licence (par exemple PolyForm Shield 1.0.0) ; vérifiez-la avant redistribution.
