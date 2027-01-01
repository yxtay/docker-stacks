# Ansible Provisioning

Provisions and hardens Docker hosts across Proxmox LXC and OCI VPS targets.

## Community Roles

- `robertdebock.bootstrap` — install Python, sudo, and basic packages for Ansible
- `robertdebock.update` — dist-upgrade + reboot-if-needed
- `lae.proxmox` — Proxmox post-install (no-sub repo, disable enterprise)
- `geerlingguy.security` — SSH hardening, fail2ban, unattended-upgrades
- `geerlingguy.docker` — Docker CE + Compose plugin

## Custom Roles

- `bootstrap` — timezone, default user, SSH key for user
- `lxc` — create Proxmox LXC container (unprivileged, nesting, ID mapping,
  device passthrough, MagicDNS resolver, root SSH key)
- `host_sysctl` — generic host sysctl drop-in (`/etc/sysctl.d/99-homelab.conf`):
  kernel forwarding, ARP flux prevention for host-network ARP scanning, and IPv6
  router advertisement acceptance with OMR route information so Matter controllers
  can reach Thread devices behind a border router
- `oci_firewall` — iptables INPUT port allows and Tailscale exit-node FORWARD
  accepts (insert, preserves OCI defaults)
- `tailscale_host` — kernel forwarding sysctls and systemd-resolved
  MagicDNS drop-in for the Tailscale node

## Prerequisites

```bash
pip install ansible
ansible-galaxy install -r requirements.yml
```

## Configure

Copy example host vars and fill in IPs and the Tailscale DNS settings:

```bash
cp host_vars/pve.yml.example host_vars/pve.yml
cp host_vars/docker-lxc.yml.example host_vars/docker-lxc.yml
cp host_vars/oci-vps.yml.example host_vars/oci-vps.yml
```

Adjust group vars:

- `group_vars/all/main.yml` — shared settings
- `group_vars/proxmox/lxc.yml` — LXC specs (cores, memory, disk)
- `group_vars/oci/main.yml` — firewall ports

`host_vars/pve.yml` also takes optional `lxc_usb_serial_source` — the Proxmox
host's stable `/dev/serial/by-id/...` path to pass a USB serial device (e.g. a
Zigbee coordinator) into the LXC as `/dev/ttyUSB0`.

## Run

```bash
# Configure Proxmox host (post-install)
ansible-playbook playbook-proxmox.yml -e ansible_user=root

# Provision Proxmox LXC + Docker
ansible-playbook playbook-lxc.yml

# Provision OCI VPS (replaces cloud-init)
ansible-playbook playbook-oci.yml

# Dist-upgrade specific hosts
ansible-playbook upgrade.yml -e target_hosts=proxmox,lxc,oci
```
