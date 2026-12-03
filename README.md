# docker-stacks

Automations with docker stacks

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

- **Home (Proxmox LXC)** — Caddy with automatic HTTPS via DuckDNS, serving
  wildcard subdomains (`*.DOMAIN`). [TinyAuth] provides forward authentication
  via OAuth (GitHub/Google) for protected services. See the
  [Proxy Stack](#proxy-stack-proxy).
- **Oracle VPS (OCI)** — Pangolin for reverse proxy, tunnelling and SSO
  authentication. See the [Pangolin Stack](#pangolin-stack-pangolin).

Web services join the `proxy` external network and carry both `caddy.*` and
`pangolin.*` labels, so a stack can run behind either proxy.

All services have deploy resource limits (1 CPU, 4 GB memory, 512 PIDs) for
isolation and stability.

[TinyAuth]: https://tinyauth.app

### Arcane Stack (`arcane/`)

Container management UI. GitOps via systemd timer (every 5 minutes).

- **arcane** — Docker container management dashboard

### Infra Stack (`infra/`)

Core infrastructure and utility services.

- **socket-proxy** — Docker socket proxy (restricted API access)
- **tailscale** — Mesh VPN
- **geoipupdate** — MaxMind GeoIP database updater (used by caddy)
- **whoami** — Request echo (debugging)
- **it-tools** — Developer utilities
- **omni-tools** — Utility toolbox (image, video, text, data)

### Monitoring Stack (`monitoring/`)

Monitoring and log viewing.

- **gomplate** — Config templating job for dozzle notifications
- **dozzle** — Real-time container log viewer
- **beszel** — Server monitoring hub
- **beszel-agent** — Monitoring agent (host network)

### Backup Stack (`backup/`)

Encrypted backups of `/apps` using restic with resticprofile orchestration.
Local repository copied to Google Drive via rclone backend.
Retention: 7 daily, 4 weekly, 3 monthly snapshots.
Failure notifications sent to ntfy.sh.
Also provides one-way sync of `/apps` to `/data/apps` for local redundancy.

- **resticprofile** — Scheduled restic backups via crond
- **rsync** — Archive copy with hardlinks, ACLs, xattrs to `/data/apps`
- **rclone** — Alternative one-way sync to `/data/apps`

### DDNS Stack (`ddns/`)

Dynamic DNS updates.

- **duckdns** — DuckDNS dynamic DNS client

### DNS Stack (`dns/`)

Network-wide DNS filtering.

- **adguard** — DNS server with ad/tracker blocking

### Network Stack (`network/`)

Network monitoring and device discovery.

- **netalertx** — Network device scanner and alerting (host network)

### Proxy Stack (`proxy/`)

Reverse proxy and authentication gateway for the home host.

- **caddy** — Reverse proxy, automatic HTTPS
- **tinyauth** — OAuth forward auth

Caddy supports optional per-deployment reverse proxy configs via
`/apps/caddy/extras/*.caddy` (glob import, safe when empty).

### Pangolin Stack (`pangolin/`)

Self-hosted tunneling and reverse proxy gateway with SSO, for the Oracle VPS.

- **gomplate** — Config templating job for pangolin and traefik
- **pangolin** — Tunnel server and resource manager
- **gerbil** — WireGuard tunnel endpoint
- **traefik** — Reverse proxy (network mode via gerbil)

### Security Stack (`security/`)

Intrusion prevention and web application firewall.

- **crowdsec** — IDS/IPS with AppSec WAF (virtual patching, generic rules)
- **crowdsec-firewall-bouncer** — Enforces CrowdSec decisions as host firewall
  rules (host network)

CrowdSec monitors Caddy and Traefik logs, syslog, auth, and kernel logs. The AppSec
engine (port 7422) inspects HTTP requests via Caddy's `appsec_url` directive.
Acquisition configs live in `acquis.d/`.

### Home Assistant Stack (`homeassistant/`)

Home automation and related services. Home Assistant, music-assistant and
tesserae use host networking for mDNS/device discovery.

- **homeassistant** — Home automation platform
- **mosquitto** — MQTT broker
- **music-assistant** — Music streaming server (SMB mount support)
- **tesserae** — E-ink photo frame display server

### Immich Stack (`immich/`)

Self-hosted photo and video management.

- **immich-server** — Main Immich server
- **immich-machine-learning** — ML inference (face detection, search)
- **redis** — Valkey cache
- **database** — PostgreSQL with VectorChord
- **gphotos2immich** — Google Photos import bridge
- **immich-kiosk** — Photo slideshow display

### Agent Stack (`agent/`)

Autonomous AI agent stack.

- **hermes** — Autonomous AI agent with persistent memory and tool use
- **socket-proxy** — Dedicated Docker socket proxy for hermes
  (untrusted code execution environment)
- **bifrost** — High-performance AI gateway with complexity-based routing,
  fallbacks, and request/response logging
- **camofox** — Anti-detection browser server for AI agents, powered by Camoufox
- **fastcrw** — Firecrawl-compatible web scrape/crawl/search API
- **gomplate** — Config templating job for searxng
- **searxng** — Self-hosted meta-search engine for agent web search
- **lightpanda** — Lightweight headless browser with CDP endpoint for agent automation
- **chrome** — Headless Chrome renderer for fastcrw via direct CDP on :9222

### Usenet Stack (`usenet/`)

Usenet streaming and indexing.

- **streamnzb** — Usenet streamer
- **aiostreams** — Stremio super-addon

### Torrent Stack (`torrent/`)

Torrent streaming and indexing.

- **trawl** — Cloudflare/CAPTCHA bypass for scraping (FlareSolverr alternative)
- **prowlarr** — Indexer manager (Usenet + Torrents)
- **decypharr** — Debrid media gateway (qBittorrent API + WebDAV)
- **radarr** — Movie manager
- **sonarr** — TV show manager
- **profilarr** — ARR profile manager

### Riven Stack (`riven/`)

Debrid streaming via [Riven TS](https://riven.tv/docs/getting-started);
intended to replace the Torrent stack. Riven mounts its FUSE filesystem at
`/mnt/remote/riven`.

- **riven** — Media orchestrator, virtual filesystem and web UI in one image
- **postgres** — PostgreSQL database
- **redis** — Valkey job queue

## Systemd Timers

Scheduled tasks via systemd user timers (`systemd/`). Install with
`bin/setup-systemd.sh`.

| Timer              | Schedule    | Purpose                            |
|--------------------|-------------|------------------------------------|
| `arcane-up`        | Every 5 min | GitOps stack sync                  |
| `rsync-apps`       | Hourly      | Local /apps → /data/apps sync      |
| `logrotate`        | Hourly      | App log rotation                   |
| `cleanup-symlinks` | Daily       | Remove broken symlinks from mounts |

## Unison

Bidirectional file sync (`unison/`). Profiles:

- **apps.prf** — Local /apps ↔ /data/apps (prefers /apps)
- **homelab.prf** — Remote sync to primary server via SSH
