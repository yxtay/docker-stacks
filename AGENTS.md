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
  - Prefer `expose` over `ports`. Use `ports` only when the service must be
    reachable from the host (e.g. by host-network containers, host services,
    edge proxies, or direct debugging access); otherwise use `expose`.
  - Avoid unnecessary quoting in `compose.yaml`; use double quotes only when
    strictly required (e.g., URLs with colons).
  - Every long-running service should have a `healthcheck`. Only add one if
    the container image does not already define a healthcheck. Specify only
    the `test` command, leaving `interval`, `timeout`, `retries` as defaults.
  - Prefer the service's built-in health check command when available
    (e.g., `valkey-cli ping`, `pg_isready`, `/dozzle healthcheck`,
    `/beszel health`). Fall back to `curl -fsSL` or `wget -qO-` for
    HTTP checks.
  - Prefer `ghcr.io` over `docker.io` registry.
  - Use host bind mounts under `/apps/<service-name>/` instead of named
    volumes.
  - Web services join the external `proxy` network shared by Caddy and
    Traefik/Pangolin.
  - Caddy reverse proxy labels follow this pattern:

    ```yaml
    labels:
      caddy: "*.{$$DOMAIN}"
      caddy.import: reverse_proxy <service-name> <service-name>:<port>
    ```

  - Use `depends_on` with `condition: service_healthy` or
    `condition: service_started` when a service requires another to be ready.
  - Prefer version tags if they are still maintained (release within
    3 months compared to `latest` tag). Otherwise, use `latest` tag.
    Digests will be added by Renovate bot.

- Security hardening (apply to all services where possible):
  - Add `security_opt: [no-new-privileges:true]` to every service except
    where a setuid helper must gain a capability (e.g. FUSE
    `fusermount3`); verify before enabling.
  - Add `cap_drop: [ALL]` and explicitly `cap_add` only what the image
    entrypoint or runtime actually uses:
    - Verify each capability by removing it in a disposable replica
      (`docker run --read-only --cap-drop ALL ...`); do not infer from
      the image family alone.
    - A non-root `user:` gets no effective container capabilities unless a
      setuid helper regains them; only keep the helper's capability in
      the bounding set.
    - Do not bypass an image entrypoint to keep `read_only: true` unless
      the runtime uid exists in `/etc/passwd`, owns its writable paths,
      and needs no root chown or privilege drop.
    - LinuxServer.io s6-overlay images: `CHOWN, DAC_OVERRIDE, SETGID,
      SETUID` (some images, e.g. `linuxserver/socket-proxy`, need none).
    - PostgreSQL: `CHOWN, DAC_OVERRIDE, SETGID, SETUID`; `FOWNER` is
      optional and only avoids a `chmod` warning.
    - Valkey: `CHOWN, SETGID, SETUID`
    - Privilege-dropping entrypoints (`s6-applyuidgid`, `su-exec`,
      `gosu`): `SETGID, SETUID`; busybox `crond` needs `SETGID` even for
      root jobs.
    - `CHOWN` only when the entrypoint or app calls `chown`; prefer
      pre-owned host bind dirs.
    - `DAC_OVERRIDE` only when the process must write paths owned by
      other uids (e.g. streamnzb, rsync).
    - `FOWNER` only for `chmod`/`utimes` on files owned by another uid
      (e.g. rsync `--times`); not needed for Arcane.
    - Network services (ports < 1024): `NET_BIND_SERVICE`
    - VPN/firewall: `NET_ADMIN`; add `NET_RAW` only for raw sockets/ICMP
      (e.g. crowdsec bouncer). Userspace Tailscale
      (`TS_USERSPACE=true`) does not need `NET_RAW`; `NET_ADMIN` is still
      required for kernel mode and `TS_ROUTES`.
    - FUSE mounts: `SYS_ADMIN` with
      `security_opt: [apparmor:unconfined]` and
      `devices: [/dev/fuse:/dev/fuse:rwm]`; non-root apps using setuid
      `fusermount3` need only `SYS_ADMIN` in the bounding set. Add
      `CHOWN, DAC_OVERRIDE` only when a root entrypoint prepares paths.
      Leave `no-new-privileges` off when the setuid helper must gain
      `SYS_ADMIN`.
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
    `read_only: true` (container runs as UID 911). Images handle
    ownership of volumes mounted to `/config` automatically.
  - When decypharr (`65534:65534`) shares `/mnt/torrent/downloads` with
    LinuxServer `*arr` services (`911:911`), set `UMASK: "000"` on
    decypharr and the `*arr` services so download symlink dirs are
    `0777` and import/delete works without ACLs; `chmod -R a+rwX` the
    existing download dirs once.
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

- Pangolin labels:
  - Use `pangolin.public-resources.<resource-key>.*` labels; the resource key
    is the Pangolin resource identifier, unique across the whole Pangolin
    instance.
  - Stacks deployed on both hosts: keep `compose.yaml` free of Pangolin labels;
    `compose.main.yaml` and `compose.home.yaml` each include `compose.yaml` and
    add only that host's keys (`<service>` vs `<service>-home`). Never put both
    hosts' keys on one container: compose `include` merges maps, so a container
    would re-apply the other host's resource key and take over its target.
    Never use the same resource key on both hosts.
  - A resource's complete definition lives in labels; each apply replaces its
    whole `rules` list, so do not split a resource between labels and the
    Pangolin dashboard.

- Network patterns:
  - Host-level prerequisites (sysctls, LXC device passthrough, LXC DNS) live
    in `ansible/`; change them there, not directly on the hosts.
  - Services needing Docker API access use a dedicated `socket-proxy`
    network (never mount docker.sock directly in app containers).
  - Use `network_mode: host` only for services requiring host network
    access (home automation, mesh VPN, firewall bouncers, system
    monitors).

- Service block ordering in compose files (read order, top to bottom):
  1. The stack's primary service — the service the stack exists for.
  2. Services the primary depends on or calls, ordered by coupling:
     direct dependencies before their own dependencies.
  3. Auxiliary or optional tools.
  4. One-shot config jobs (e.g. `gomplate`) last: they gate `compose up`
     through `service_completed_successfully` but are not services the stack
     is for.
  - Stacks with more than five services separate the groups with
    `# --- <role> ---` comments.
  - README per-stack service bullets list services in the same order.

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
