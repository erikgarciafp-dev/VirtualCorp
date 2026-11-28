#!/usr/bin/env bash
# Demana de nou la IP per DHCP a un contenidor LXC perque agafi la reserva de Kea.
# Us: renew_lxc_lease.sh <vmid> <ip_esperada>
set -euo pipefail
vmid=${1:?Us: renew_lxc_lease.sh <vmid> <ip_esperada>}
expected=${2:?Us: renew_lxc_lease.sh <vmid> <ip_esperada>}
pve_host=${PVE01_IP:-10.7.0.133}
ssh_key=${SSH_KEY:-$HOME/.ssh/vcorp_sysadmin}
pve() { ssh -i "$ssh_key" -o StrictHostKeyChecking=accept-new "root@$pve_host" "$@"; }
if pve "pct exec $vmid -- ip -4 -br a show eth0" | grep -q "[[:space:]]${expected}/"; then
  echo "El contenidor $vmid ja te $expected; no cal renovar."
  exit 0
fi
pve "pct exec $vmid -- sh -c 'dhclient -r eth0; dhclient eth0'"
echo "Renovacio feta al contenidor $vmid."
