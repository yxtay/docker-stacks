# AI Agent Instructions

Always review README.md and update it and AGENTS.md.
AGENTS.md should not repeat information that is already in README.md
and should include information relevant to agents only.

## Agent Workflows

### Pre-commit

Agents should ensure that pre-commit hooks are installed and run before
submitting changes.

- Install: `pre-commit install`
- Run on all files: `pre-commit run --all-files`

### CI & Linting

- **MegaLinter**: If MegaLinter fails in CI, check the `megalinter-reports/`
  directory (if available in artifacts) or logs for specific failures.
- **Renovate**: Be aware that Renovate is configured to automerge minor and
  digest updates.

### Conventions

- Commits should follow conventional commits style.
- Formatting is enforced via pre-commit hooks for YAML, Shell scripts (shfmt),
  and Markdown.

## Docker Stacks & Arcane

- For Docker Compose files (managed via Arcane):
  - Do not set `container_name`.
  - Use `expose` instead of `ports` for port configuration.
  - Avoid unnecessary quoting in `compose.yaml`; use double quotes only when
    strictly required (e.g., URLs with colons).
  - Every service should have a `healthcheck`. Only add one if the container
    image does not already define a healthcheck. Specify only the `test`
    command, leaving `interval`, `timeout`, `retries` as defaults.
  - Prefer the service's built-in health check command when available
    (e.g., `valkey-cli ping`, `pg_isready`, `/dozzle healthcheck`,
    `/beszel health`). Fall back to `curl -fsSL` or `wget -qO-` for
    HTTP checks.
  - Prefer `ghcr.io` over `docker.io` registry.
  - Use host bind mounts under `/apps/<service-name>/` instead of named
    volumes.
  - All stacks join the `caddy` external network for Caddy
    integration.
  - Caddy reverse proxy labels follow this pattern:

    ```yaml
    labels:
      caddy: "*.{$$DOMAIN}"
      caddy.import: reverse_proxy <service-name> <service-name>:<port>
    ```

  - Use `depends_on` with `condition: service_healthy` or
    `condition: service_started` when a service requires another to be ready.
  - Images must support `linux/arm64`. Prefer version tags if they are
    still maintained (release within 3 months compared to `latest` tag).
    Otherwise, use `latest` tag. Digests will be added by Renovate bot.
    Exception: the `tei-*` sidecars use the TEI CPU image, which is
    published for `linux/amd64` only.

- Security hardening (apply to all services where possible):
  - Add `security_opt: [no-new-privileges:true]` to every service.
  - Add `cap_drop: [ALL]` and explicitly `cap_add` only required
    capabilities:
    - LinuxServer.io images: `CHOWN, DAC_OVERRIDE, SETGID, SETUID`
    - PostgreSQL: `CHOWN, DAC_OVERRIDE, FOWNER, SETGID, SETUID`
    - Valkey: `CHOWN, SETGID, SETUID`
    - Network services (ports < 1024): `NET_BIND_SERVICE`
    - VPN/firewall: `NET_ADMIN, NET_RAW`
    - FUSE mounts: `CHOWN, DAC_OVERRIDE, SYS_ADMIN` with
      `security_opt: [apparmor:unconfined]` and
      `devices: [/dev/fuse:/dev/fuse:rwm]`
  - Add `read_only: true`. Size every tmpfs mount to `size=1g` (unsized
    mounts default to 50% of host RAM); mount persistent writable paths
    as volumes.
  - Prefer `/tmp:size=1g` for scratch and cache writes. Add
    `/run:exec,size=1g` only when the app writes runtime sockets/pids
    there; verify by testing without it. Only add `/tmp` if the service
    actually writes there.
  - Before adding a non-`/tmp` tmpfs path, try an env override to `/tmp`
    and verify it in a disposable `docker run --read-only` replica. Use
    standard XDG names: `XDG_DATA_HOME=/tmp` for `~/.local/share` writes
    (lightpanda `iid`), `XDG_CACHE_HOME=/tmp` for `~/.cache` writes
    (chrome fontconfig). Hardcoded paths (e.g. resticprofile
    `/etc/crontabs`, postgres `/etc/postgresql`, nginx
    `/var/cache/nginx`) still need tmpfs.
  - Where `read_only: true` cannot be enabled, leave an inline comment
    on the service naming the concrete blocker, e.g.
    `# no read_only: <reason>`.
  - LinuxServer.io images: `PUID`/`PGID` has no effect under
    `read_only: true` when the image init runs (container runs as UID
    911). Images handle ownership of volumes mounted to `/config`
    automatically. If init cannot run read-only (e.g. homeassistant
    renames `python3.14.bak` and runs `usermod`), bypass the entrypoint
    and set `user` to match the host volume owner, plus the env/path
    overrides the app needs.
  - Where an app writes a file under a read-only rootfs, bind-mount a
    pre-created host file over it (e.g.
    `/apps/streamnzb/ffprobe:/app/ffprobe`); a missing bind source is
    created as a directory by Compose.
  - Add resource limits to every service:

    ```yaml
    deploy:
      resources:
        limits:
          cpus: 1
          memory: 4g
          pids: 512
    ```

- Environment variables:
  - Use YAML anchors (`&envs`) for shared `PUID`/`PGID`/`TZ` in stacks
    with multiple LinuxServer.io containers.
  - Mark required variables with `${VAR:?}` (fail-fast if unset).
  - Mark optional variables with `${VAR:-default}`.

- Volume mount propagation:
  - Use `rslave` for mounts that receive FUSE unmounts from host
    (e.g., `/mnt/remote:/mnt/remote:rslave` in arr containers).
  - Use `rshared` for mounts that propagate FUSE mounts to other
    containers (e.g., rclone service mounting to `/mnt/remote:rshared`).

- Caddy labels:
  - Protected services: `caddy.import: reverse_proxy_auth <name> <name>:<port>`
  - Public services: `caddy.import: reverse_proxy <name> <name>:<port>`
  - API path bypass (tinyauth):
    `tinyauth.apps.<name>.path.allow: \/api`

- Network patterns:
  - All web services join external `caddy` network.
  - Services needing Docker API access use a dedicated `socket-proxy`
    internal network (never mount docker.sock directly in app containers).
  - Use `network_mode: host` only for services requiring host network
    access (home automation, firewall bouncers, system monitors).

- Key ordering in compose files:
  - Top-level: `services`, `volumes`, `networks`, `secrets`, `configs`.
  - Service-level (grouped by concern):
    1. Identity: `image`, `build`, `pull_policy`, `platform`, `profiles`
    2. Execution: `entrypoint`, `command`, `working_dir`, `user`,
       `init`, `tty`, `stdin_open`
    3. Dependencies: `depends_on`, `extends`
    4. Configuration: `environment`, `env_file`, `secrets`, `configs`
    5. Runtime: `cap_add`, `cap_drop`, `security_opt`, `devices`,
       `privileged`, `read_only`, `shm_size`, `ulimits`, `gpus`,
       `group_add`, `sysctls`, `pid`, `ipc`, `uts`, `userns_mode`
    6. Storage: `volumes`, `tmpfs`
    7. Networking: `ports`, `expose`, `hostname`, `networks`,
       `network_mode`, `extra_hosts`, `dns`
    8. Lifecycle: `healthcheck`, `restart`, `deploy`,
       `stop_grace_period`, `stop_signal`, `post_start`, `pre_stop`
    9. Metadata: `labels`, `annotations`, `logging`
