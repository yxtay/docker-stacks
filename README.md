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

Web services join a shared external network. Most stacks carry proxy labels for
both hosts, so the same stack can be deployed behind either; services that only
make sense locally carry local labels alone.

Stacks deployed on both hosts carry Pangolin resource labels in per-host
overlays: `compose.main.yaml` holds the VPS resource keys and
`compose.home.yaml` the home-host keys (same key with a `-home` suffix); each
overlay includes `compose.yaml` and carries only its own host's keys. Pangolin
matches resources across the instance by the label resource key, so a single
key cannot be used on two hosts. Each host's Arcane gitops sync points at its
own overlay.

Every service sets deploy resource limits. The baseline is modest, with
individual services raising CPU or memory where the workload needs it.

### Arcane Stack (`arcane/`)

Docker management UI that also drives deployment: it tracks this repository and
restages changed projects. A scheduled job keeps the Arcane container itself up
to date.

- **arcane** — Docker management dashboard and deployment driver

### Infra Stack (`infra/`)

Core infrastructure and shared utilities.

- **socket-proxy** — Docker API proxy exposing a restricted subset of endpoints
  to trusted services
- **tailscale** — Tailscale node for mesh access in kernel mode on host
  networking, optionally advertising subnet routes; host services resolve
  MagicDNS names via the node's `100.100.100.100` resolver (Proxmox LXC DNS
  config, or systemd-resolved split-DNS drop-in on the VPS)
- **geoipupdate** — MaxMind GeoIP database refresh, shared with the proxies
- **whoami** — Request echo (debugging)
- **it-tools** — Developer and conversion utilities
- **omni-tools** — Client-side image, video, PDF, text and data tools

### Monitoring Stack (`monitoring/`)

Container and host monitoring.

- **gomplate** — One-shot job rendering the dozzle notification config
- **dozzle** — Real-time container log viewer with container actions
- **beszel** — Server monitoring hub with history, container stats and alerts
- **beszel-agent** — Host agent feeding the hub (host network)
- **otel-collector** — OpenTelemetry Collector gateway exposing OTLP and scraping
  host, Docker container, and Prometheus metrics; in-stack scrape targets are
  static and other stacks' targets use DNS service discovery, keeping scrape
  `job` and `instance` labels
- **victoriametrics** — Metrics store with 31-day default retention,
  Prometheus-compatible names and labels, and built-in vmui UI

### Backup Stack (`backup/`)

Encrypted backups of application data using restic, orchestrated by
resticprofile. Snapshots go to a local repository and are copied to remote
storage through rclone. Retention keeps a ladder of daily, weekly and monthly
snapshots, with prune. Stale repository locks are cleared automatically.
Failures are pushed to a notification topic. The stack also provides
one-way sync of application data for local redundancy.

- **resticprofile** — Scheduled backup, retention, copy and verification
- **rsync** — Archive copy preserving hardlinks, ACLs and xattrs
- **rclone** — Alternative one-way sync, and the remote repository backend

### DDNS Stack (`ddns/`)

- **duckdns** — Keeps a DuckDNS hostname current, and provides the credentials
  the proxies use for certificate issuance

### Network Stack (`network/`)

- **netalertx** — Network device discovery and change alerting (host network
  by default)

### Proxy Stack (`proxy/`)

Reverse proxy and authentication gateway for the home host.

- **caddy** — Reverse proxy with automatic HTTPS, from a custom image bundling
  dynamic DNS, intrusion prevention, geo data and container label discovery
- **tinyauth** — Forward-auth server protecting proxied routes, with OAuth
  providers

Caddy supports optional per-deployment reverse proxy configs via an import
glob, which is safe when empty.

### Pangolin Stack (`pangolin/`)

Self-hosted tunnelling and reverse proxy gateway with SSO, for the public VPS.

- **gomplate** — One-shot job rendering gateway and proxy config
- **pangolin** — Tunnel server, resource manager and SSO control plane
- **gerbil** — WireGuard tunnel endpoint; owns the public-facing ports
- **traefik** — Edge reverse proxy with automatic certificates and an
  intrusion-prevention plugin; shares gerbil's network namespace and routes
  traffic arriving through the tunnel

### Security Stack (`security/`)

Intrusion prevention and web application firewall.

- **crowdsec** — Detection engine with an AppSec WAF (virtual patching,
  generic rules)
- **crowdsec-firewall-bouncer** — Enforces decisions as host firewall rules
  (host network)

CrowdSec reads proxy container logs, syslog, auth and kernel logs, with
acquisition configs kept alongside the stack. The AppSec engine inspects
requests inline while it is reachable, and the public proxy enforces
decisions through a bouncer plugin, which fails closed once the decisions
stream stays unreachable past a grace period. Requests pass uninspected
while AppSec itself is unreachable, so a CrowdSec restart does not 403 the
edge. Hub data files in `/apps/crowdsec/data` must be real files, not
`/staging` symlinks, so startup hub upgrades can update them under a
read-only root filesystem.

### Agent Stack (`agent/`)

An autonomous AI agent and the services it relies on.

- **hermes** — Autonomous AI agent with persistent memory and tool use
- **hindsight** — Self-hosted memory service for the agent, with a control plane
  UI backed by an embedded PostgreSQL database; embeddings and reranking are
  served by the TEI sidecars
- **tei-embeddings**, **tei-reranker** — Text Embeddings
  Inference sidecars serving Hindsight's `hs-embed-1` and `hs-rerank-1` models
- **socket-proxy** — Dedicated Docker API proxy for the agent, which executes
  untrusted code
- **camofox** — Stealth browser server for AI agents, powered by Camoufox,
  with an optional remote view
- **fastcrw** — Scrape, crawl, map, search and extract API returning markdown
  or JSON, compatible with the Firecrawl API; escalates from a plain HTTP fetch
  to headless browsers when a page needs rendering
- **gomplate** — One-shot job rendering search engine config
- **searxng** — Self-hosted meta-search engine for agent web search
- **lightpanda** — Lightweight headless browser, the cheap render tier
- **chrome** — Full headless browser, the fallback render tier

### Home Assistant Stack (`homeassistant/`)

Home automation. Most services here need host networking for device discovery
or to reach a broker on the host.

- **homeassistant** — Home automation platform
- **matter-server** — Matter controller (Matter.js server) for the Home Assistant
  Matter integration, listening on loopback WebSocket
- **mosquitto** — MQTT broker with password authentication
- **music-assistant** — Music server with player and provider integrations,
  optionally mounting network shares
- **otbr** — OpenThread border router for Matter-over-Thread devices, using a
  ZBDongle-E RCP radio passed into the LXC
- **tesserae** — Dashboard server for e-ink displays: compose tiles in a
  browser, render headless, push frames to panels over a local protocol

### Immich Stack (`immich/`)

Self-hosted photo and video management.

- **immich-server** — Main Immich server (web UI, API, thumbnails)
- **immich-machine-learning** — ML inference for face detection and smart
  search
- **redis** — Valkey cache
- **database** — PostgreSQL with a vector search extension
- **gphotos2immich** — Syncs Google Photos shared albums into Immich, with
  optional upload of new assets back to Google Photos
- **immich-kiosk** — Kiosk-style slideshow frontend for Immich albums

### Riven Stack (`riven/`)

Debrid media automation.

- **riven** — Orchestrator that scrapes content sources, streams from debrid
  providers and exposes the result as a FUSE virtual filesystem for media
  servers; web UI included in the same image
- **postgres** — PostgreSQL database
- **redis** — Valkey job queue and cache

### Usenet Stack (`usenet/`)

Usenet streaming.

- **streamnzb** — Single place to configure Usenet providers, indexers and
  ranking rules; streams releases on demand and serves both a Stremio addon
  and a Newznab API for the \*arr apps. Its embedded `ffprobe` is cached at
  `/apps/streamnzb/ffprobe`; the host file must exist before starting the
  stack
- **aiostreams** — Stremio addon aggregator: merges addon, debrid and Usenet
  sources into one filtered, sorted stream list

### Torrent Stack (`torrent/`)

Torrent streaming and indexing.

- **trawl** — Self-hosted scraping service that solves browser challenges and
  CAPTCHAs; drop-in replacement for FlareSolverr, so indexers can use it
- **prowlarr** — Indexer manager shared by the \*arr apps, for Usenet and
  torrents
- **decypharr** — Debrid and Usenet gateway: mock torrent and NZB client APIs
  for the \*arr apps, with remote content mounted locally; runs as `65534`
  with `UMASK=000` so its download folders are writable by the \*arr apps
- **radarr** — Movie manager
- **sonarr** — TV show manager
- **profilarr** — Version-controls, tests and syncs quality profiles and
  custom formats to Radarr and Sonarr, built from community databases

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
