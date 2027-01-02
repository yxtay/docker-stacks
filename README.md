# docker-stacks

Docker Compose stacks, provisioning and host automation for a small
multi-host homelab.

## OCI Resource Manager

The [`oci-rm/`](oci-rm/) directory contains a Terraform stack for OCI Resource
Manager that provisions an ARM Always Free VPS. See
[`oci-rm/README.md`](oci-rm/README.md) for setup and usage.

## Ansible Provisioning

The [`ansible/`](ansible/) directory provisions and hardens Docker hosts across
Proxmox LXC and OCI VPS targets. See [`ansible/README.md`](ansible/README.md)
for setup and usage.

## Docker Stacks

Stacks run on more than one host, each with its own reverse proxy and
authentication layer:

- **Home host** — Caddy for reverse proxy, TinyAuth for authentication. See
  the [Proxy Stack](#proxy-stack-proxy).
- **Public VPS** — Pangolin for reverse proxy, tunnelling and SSO
  authentication. See the [Pangolin Stack](#pangolin-stack-pangolin).

### Arcane Stack (`arcane/`)

Docker management UI that also drives deployment: it tracks this repository and
restages changed projects.

- **arcane** — Docker management dashboard and deployment driver

### Infra Stack (`infra/`)

Core infrastructure and shared utilities.

- **socket-proxy** — Docker API proxy exposing a restricted subset of endpoints
  to trusted services
- **tailscale** — Mesh VPN node, optionally advertising subnet routes
- **geoipupdate** — MaxMind GeoIP database refresh, shared with the proxies
- **whoami** — Request echo (debugging)
- **it-tools** — Developer and conversion utilities
- **omni-tools** — Client-side image, video, PDF, text and data tools

### Monitoring Stack (`monitoring/`)

Container and host monitoring.

- **dozzle** — Real-time container log viewer with container actions
- **beszel** — Server monitoring hub with history, container stats and alerts
- **beszel-agent** — Host agent feeding the hub
- **otel-collector** — OpenTelemetry Collector gateway exposing OTLP and
  scraping host, Docker container and Prometheus metrics
- **victoriametrics** — Prometheus-compatible metrics store with a query UI
- **gomplate** — Renders the dozzle notification config

### Backup Stack (`backup/`)

Encrypted backups of application data using restic, orchestrated by
resticprofile. Snapshots go to a local repository and are copied to remote
storage through rclone. Retention keeps a ladder of daily, weekly and monthly
snapshots. The stack also provides one-way sync of application data for local
redundancy.

- **resticprofile** — Scheduled backup, retention, copy and verification
- **rsync** — Archive copy of application data
- **rclone** — Alternative one-way sync, and the remote repository backend

### DDNS Stack (`ddns/`)

- **duckdns** — Keeps a DuckDNS hostname current

### Network Stack (`network/`)

- **netalertx** — Network device discovery and change alerting

### Proxy Stack (`proxy/`)

Reverse proxy and authentication gateway for the home host.

- **caddy** — Reverse proxy with automatic HTTPS, dynamic DNS and intrusion
  prevention
- **tinyauth** — Forward-auth server protecting proxied routes, with OAuth
  providers

### Pangolin Stack (`pangolin/`)

Self-hosted tunnelling and reverse proxy gateway with SSO, for the public VPS.

- **pangolin** — Tunnel server, resource manager and SSO control plane
- **gerbil** — WireGuard tunnel endpoint
- **traefik** — Edge reverse proxy with automatic certificates and an
  intrusion-prevention plugin
- **gomplate** — Renders gateway and proxy config

### Security Stack (`security/`)

Intrusion prevention and web application firewall.

- **crowdsec** — Detection engine with an AppSec WAF (virtual patching,
  generic rules)
- **crowdsec-firewall-bouncer** — Enforces decisions as host firewall rules

CrowdSec reads proxy container logs, syslog, auth and kernel logs. The AppSec
engine inspects requests inline while it is reachable, and the public proxy
enforces decisions through a bouncer plugin.

### Agent Stack (`agent/`)

An autonomous AI agent with its memory backend and Docker API access.

- **hermes** — Autonomous AI agent with persistent memory and tool use
- **hindsight** — Self-hosted memory service for the agent, with a control plane
  UI; embeddings and reranking are served by the TEI sidecars
- **tei-embeddings**, **tei-reranker** — Text Embeddings
  Inference sidecars serving Hindsight's embedder and reranker models
- **socket-proxy** — Dedicated Docker API proxy for the agent, which executes
  untrusted code

### Agent Web Stack (`agent-web/`)

Web access services for the agent: `fastcrw` is the scraping gateway, backed by
`searxng` search and headless browser render tiers.

- **fastcrw** — Scrape, crawl, map, search and extract API returning markdown
  or JSON, compatible with the Firecrawl API; uses `searxng` for search and
  headless browsers for rendered pages
- **searxng** — Self-hosted meta-search engine, the search backend for fastcrw
- **lightpanda** — Lightweight headless browser, the cheap render tier
- **chrome** — Full headless browser, the fallback render tier
- **camofox** — Stealth browser server for AI agents, powered by Camoufox,
  with an optional remote view
- **gomplate** — Renders the search engine config

### Home Assistant Stack (`homeassistant/`)

Home automation.

- **homeassistant** — Home automation platform
- **mosquitto** — MQTT broker with password authentication
- **matter-server** — Matter controller for the Home Assistant Matter
  integration
- **music-assistant** — Music server with player and provider integrations
- **tesserae** — Dashboard server for e-ink displays

### Immich Stack (`immich/`)

Self-hosted photo and video management.

- **immich-server** — Main Immich server (web UI, API, thumbnails)
- **immich-machine-learning** — ML inference for face detection and smart
  search
- **database** — PostgreSQL with a vector search extension
- **redis** — Valkey cache
- **gphotos2immich** — Syncs Google Photos shared albums into Immich, with
  optional upload of new assets back to Google Photos
- **immich-kiosk** — Kiosk-style slideshow frontend for Immich albums

### Riven Stack (`riven/`)

Debrid media automation.

- **riven** — Orchestrator that scrapes content sources, streams from debrid
  providers and exposes the result as a FUSE virtual filesystem for media
  servers; includes a web UI
- **postgres** — PostgreSQL database
- **redis** — Valkey job queue and cache

### Usenet Stack (`usenet/`)

Usenet streaming.

- **streamnzb** — Single place to configure Usenet providers, indexers and
  ranking rules; streams releases on demand and serves both a Stremio addon
  and a Newznab API for the \*arr apps
- **aiostreams** — Stremio addon aggregator: merges addon, debrid and Usenet
  sources into one filtered, sorted stream list

### Torrent Stack (`torrent/`)

Torrent streaming and indexing.

- **radarr** — Movie manager
- **sonarr** — TV show manager
- **prowlarr** — Indexer manager shared by the \*arr apps, for Usenet and
  torrents
- **trawl** — Self-hosted scraping service that solves browser challenges and
  CAPTCHAs; drop-in replacement for FlareSolverr, so indexers can use it
- **decypharr** — Debrid and Usenet gateway: mock torrent and NZB client APIs
  for the \*arr apps, with remote content mounted locally
- **profilarr** — Version-controls, tests and syncs quality profiles and
  custom formats to Radarr and Sonarr, built from community databases

### Ebooks Stack (`ebooks/`)

Ebook library and acquisition.

- **calibre-web-automated** — Calibre library manager with automated ingest,
  conversion and metadata; serves the OPDS catalogue and reader progress sync
- **shelfmark** — Book search and download frontend that imports finished
  books into calibre-web-automated, downloading through Soulseek
- **slskd** — Soulseek client that downloads the books requested through
  Shelfmark

## Systemd Timers

Scheduled tasks via systemd user timers (`systemd/`). Install with
`bin/setup-systemd.sh`.

| Timer              | Schedule    | Purpose                      |
|--------------------|-------------|------------------------------|
| `arcane-up`        | Every 5 min | Update and redeploy Arcane   |
| `rsync-apps`       | Hourly      | Local data mirror            |
| `logrotate`        | Hourly      | Application log rotation     |
| `cleanup-symlinks` | Daily       | Remove broken mount symlinks |

## Unison

Bidirectional file sync (`unison/`). Profiles:

- **apps.prf** — Local data mirror pair, preferring one side
- **homelab.prf** — Workstation ↔ server over SSH, newest wins
