# docker-stacks

Docker Compose stacks, Ansible provisioning and host automation for a
two-host homelab.

## OCI Resource Manager

The [`oci-rm/`](oci-rm/) directory contains a Terraform stack for OCI Resource
Manager that provisions an ARM Always Free VPS. See
[`oci-rm/README.md`](oci-rm/README.md) for setup and usage.

## Ansible Provisioning

The [`ansible/`](ansible/) directory provisions and hardens Docker hosts across
Proxmox LXC and OCI VPS targets. See [`ansible/README.md`](ansible/README.md)
for setup and usage.

## Docker Stacks

Stacks run on two hosts, each with its own reverse proxy and authentication:

- **Home (Proxmox LXC)** — Caddy and TinyAuth for reverse proxy and
  authentication. See the [Proxy Stack](#proxy-stack-proxy).
- **Oracle VPS (OCI)** — Pangolin for reverse proxy, tunnelling and SSO
  authentication. See the [Pangolin Stack](#pangolin-stack-pangolin).

Web services join the `proxy` external network. Most also carry both `caddy.*`
and `pangolin.*` labels, so the same stack can be deployed behind either proxy;
services that only make sense on the home host carry `caddy.*` labels alone.

Every service sets `deploy.resources.limits`. Most use 1 CPU, 4 GB memory and
512 PIDs; individual services override it in their compose file where needed.

### Arcane Stack (`arcane/`)

Docker management UI that also performs the GitOps sync for the other stacks:
it polls this repo and restages changed projects. The `arcane-up` timer keeps
the Arcane container itself on the latest `main`.

- **arcane** — Docker management dashboard and GitOps driver

### Infra Stack (`infra/`)

Core infrastructure and shared utilities.

- **socket-proxy** — Docker API proxy with a restricted endpoint allowlist,
  bound to `127.0.0.1:2375` (shared by caddy, dozzle, tinyauth, crowdsec)
- **tailscale** — Tailscale node in userspace mode, optional subnet routes
- **geoipupdate** — MaxMind GeoIP database refresh into `/apps/geoip` for
  caddy and pangolin
- **whoami** — Request echo (debugging)
- **it-tools** — Developer and conversion utilities
- **omni-tools** — Client-side image, video, PDF, text and data tools

### Monitoring Stack (`monitoring/`)

Container and host monitoring.

- **gomplate** — One-shot job rendering dozzle notification config
- **dozzle** — Real-time container log viewer with actions, via socket-proxy
- **beszel** — Server monitoring hub with history, Docker stats and alerts
- **beszel-agent** — Host agent feeding the hub (host network)

### Backup Stack (`backup/`)

Encrypted backups of `/apps` using restic, orchestrated by resticprofile.
Snapshots land in a local repository at `/backups/restic` and are copied to
Dropbox through rclone. Retention: 7 daily, 4 weekly, 3 monthly, with prune.
Failures are sent to ntfy.sh. The stack also provides one-way sync of `/apps`
to `/data/apps` for local redundancy.

- **resticprofile** — Scheduled backup, retention, copy and check via crond
- **rsync** — Hourly archive copy with hardlinks, ACLs and xattrs to
  `/data/apps`
- **rclone** — One-way sync alternative to rsync for the `/apps` → `/data/apps`
  copy (the restic copy uses resticprofile's bundled rclone, configured from
  `/apps/rclone/rclone.conf`)

### DDNS Stack (`ddns/`)

- **duckdns** — Keeps the DuckDNS A record for `DOMAIN` current (also used by
  Caddy and Traefik for the ACME DNS challenge)

### DNS Stack (`dns/`)

- **adguard** — LAN DNS server with ad/tracker blocklists; DoH served through
  Caddy at `/dns-query`

### Network Stack (`network/`)

- **netalertx** — Network device discovery and change alerting (host network
  by default, configurable)

### Proxy Stack (`proxy/`)

Reverse proxy and authentication gateway for the home host.

- **caddy** — Reverse proxy with automatic HTTPS. Custom image bundling
  DuckDNS ACME, CrowdSec, GeoIP and Docker label discovery
- **tinyauth** — Forward-auth server (OIDC) protecting Caddy routes, with
  GitHub and Google OAuth

Caddy supports optional per-deployment reverse proxy configs via
`/apps/caddy/extras/*.caddy` (glob import, safe when empty).

### Pangolin Stack (`pangolin/`)

Self-hosted tunnelling and reverse proxy gateway with SSO, for the Oracle VPS.

- **gomplate** — One-shot job rendering pangolin and traefik config
- **pangolin** — Tunnel server, resource manager and SSO control plane
- **gerbil** — WireGuard tunnel endpoint; publishes host ports 80, 443 and
  UDP 51820, 21820
- **traefik** — Edge reverse proxy with Let's Encrypt and a CrowdSec bouncer
  plugin; shares gerbil's network namespace and routes traffic from Pangolin

### Security Stack (`security/`)

Intrusion prevention and web application firewall.

- **crowdsec** — Detection engine with AppSec WAF (virtual patching, generic
  rules)
- **crowdsec-firewall-bouncer** — Enforces decisions as host iptables rules
  (host network)

CrowdSec reads Caddy and Traefik container logs, syslog, auth and kernel logs;
acquisition configs live in `acquis.d/`. The AppSec engine listens on 7422 and
is called by Caddy's `appsec_url`; Traefik enforces decisions through its
bouncer plugin.

### Agent Stack (`agent/`)

Autonomous AI agent and the services it uses.

- **hermes** — Autonomous AI agent with persistent memory and tool use
- **socket-proxy** — Dedicated Docker socket proxy for hermes (untrusted code
  execution environment)
- **bifrost** — OpenAI-compatible AI gateway. Routes model aliases (`auto`,
  `multimodal`) to provider chains with automatic fallbacks, and logs
  requests to SQLite
- **camofox** — Stealth browser server for AI agents, powered by Camoufox
  (also exposes a VNC view)
- **fastcrw** — Scrape, crawl, map, search and extract API returning markdown
  or JSON; Firecrawl-compatible routes, with a renderer ladder of HTTP →
  lightpanda → chrome
- **gomplate** — One-shot job rendering searxng settings
- **searxng** — Self-hosted meta-search engine for agent web search
- **lightpanda** — Lightweight headless browser, first CDP renderer tier
- **chrome** — Headless Chrome shell, final CDP renderer tier for fastcrw

### Home Assistant Stack (`homeassistant/`)

Home automation. Home Assistant, music-assistant and tesserae use host
networking for mDNS discovery and MQTT access.

- **homeassistant** — Home automation platform
- **mosquitto** — MQTT broker with password authentication
- **music-assistant** — Music server with player/provider integrations (mounts
  SMB shares when enabled)
- **tesserae** — Dashboard server for e-ink panels: compose tiles in a
  browser, render headless, push to panels over MQTT or HTTP

### Immich Stack (`immich/`)

Self-hosted photo and video management.

- **immich-server** — Main Immich server (web UI, API, thumbnails)
- **immich-machine-learning** — ML inference for face detection and smart
  search
- **redis** — Valkey cache
- **database** — PostgreSQL with VectorChord for vector search
- **gphotos2immich** — Syncs Google Photos shared albums into Immich, with
  optional upload of new Immich assets back to Google Photos; config via web UI
- **immich-kiosk** — Kiosk-style slideshow frontend for Immich albums

### Riven Stack (`riven/`)

Debrid media automation.

- **riven** — Orchestrator that scrapes content sources, streams from debrid
  and exposes the result as a FUSE virtual filesystem for Plex/Jellyfin; web
  UI included in the same `riven-ts` image
- **postgres** — PostgreSQL database
- **redis** — Valkey job queue and cache

### Usenet Stack (`usenet/`)

Usenet streaming.

- **streamnzb** — Single place to configure Usenet providers, indexers and
  ranking rules; streams releases on demand and serves a Stremio addon plus a
  Newznab API for Sonarr/Radarr
- **aiostreams** — Stremio addon aggregator: merges addon, debrid and Usenet
  sources into one filtered, sorted stream list

### Torrent Stack (`torrent/`)

Torrent streaming and indexing.

- **trawl** — Self-hosted scraping service that solves Cloudflare and CAPTCHA
  challenges; FlareSolverr-compatible `/v1` API, so Prowlarr can use it
  as a FlareSolverr replacement
- **prowlarr** — Indexer manager shared by the *arr apps (Usenet and torrents)
- **decypharr** — Debrid/Usenet gateway: mock qBittorrent and SABnzbd APIs for
  the *arr apps, with remote content mounted through FUSE/WebDAV
- **radarr** — Movie manager
- **sonarr** — TV show manager
- **profilarr** — Version-controls, tests and syncs quality profiles and
  custom formats to Radarr/Sonarr, built on TRaSH Guides and other databases

## Systemd Timers

Scheduled tasks via systemd user timers (`systemd/`). Install with
`bin/setup-systemd.sh`.

| Timer              | Schedule    | Purpose                      |
| ------------------ | ----------- | ---------------------------- |
| `arcane-up`        | Every 5 min | Redeploy Arcane from `main`  |
| `rsync-apps`       | Hourly      | `/apps` → `/data/apps` sync  |
| `logrotate`        | Hourly      | App log rotation, size-based |
| `cleanup-symlinks` | Daily       | Remove broken mount symlinks |

## Unison

Bidirectional file sync (`unison/`). Profiles:

- **apps.prf** — Local /apps ↔ /data/apps (prefers /apps)
- **homelab.prf** — Workstation ↔ primary server over SSH (newest wins)
