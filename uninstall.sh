#!/usr/bin/env bash
# Speedscore Netview for Linux: uninstall.
#   curl -fsSL https://raw.githubusercontent.com/Ericsipad/speedscore-netview/main/uninstall.sh | sudo bash
# Keeps the results in /var/lib/speedscore-netview and the snapshots taken before updates in
# /var/lib/speedscore-netview-system; add "-s -- --purge" after "bash" to delete them too.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Run it with sudo." >&2; exit 1; }
purge=no
[ "${1:-}" = "--purge" ] && purge=yes
systemctl stop speedscore-netview-system-op.service >/dev/null 2>&1 || true
systemctl disable --now speedscore-netview.service speedscore-netview-recovery.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/speedscore-netview.service /etc/systemd/system/speedscore-netview-recovery.service
systemctl daemon-reload
# The VPNs of off-net ranges, what they wrote for strongSwan, and the firewall table of the speed tests.
for u in $(systemctl list-units --all --plain --no-legend 'speedscore-netview-vpn@*' 2>/dev/null | awk '{ print $1 }'); do
  systemctl stop "$u" >/dev/null 2>&1 || true
done
rm -f /etc/systemd/system/speedscore-netview-vpn@.service /etc/swanctl/conf.d/nv*.conf /etc/swanctl/x509ca/nv*.pem
if [ -e /etc/speedscore-netview/own-strongswan ]; then systemctl stop strongswan >/dev/null 2>&1 || true; fi
rm -rf /etc/speedscore-netview/vpn /etc/speedscore-netview/own-strongswan /run/speedscore-netview
for i in /sys/class/net/nv* /sys/class/net/nx* /sys/class/net/nl*; do
  [ -e "$i" ] && ip link del "$(basename "$i")" >/dev/null 2>&1 || true
done
systemctl daemon-reload
nft delete table inet speedscore_netview >/dev/null 2>&1 || true
nft delete table inet speedscore_netview_edge >/dev/null 2>&1 || true
if ufw status 2>/dev/null | grep -q '^Status: active'; then
  # Only the rules this program made (they carry its comments); every other rule stays, also one of your own for
  # the same port.
  for mark in 'Speedscore Netview ports' 'Speedscore Netview Personal VPN' 'Speedscore Netview recovery page'; do
    ufw show added 2>/dev/null | sed -n "s/^ufw \\(allow .*\\) comment '$mark'\$/\\1/p" | while read -r rule; do
      # shellcheck disable=SC2086
      ufw delete $rule >/dev/null 2>&1 || true
    done
  done
fi
# The addresses of the IP ranges typed on speedscore.net that the program put on the network port.
if [ -f /var/lib/speedscore-netview/added-addresses.json ]; then
  tr '[]' '\n\n' < /var/lib/speedscore-netview/added-addresses.json | sed -n 's/^"\([0-9.]*\)","\([A-Za-z0-9_.@:-]*\)"$/\1 \2/p' | while read -r addr dev; do
    ip addr del "$addr/32" dev "$dev" >/dev/null 2>&1 || true
  done
  rm -f /var/lib/speedscore-netview/added-addresses.json
fi
rm -f /etc/sudoers.d/speedscore-netview /usr/local/bin/speedscore-netview /usr/local/bin/speedscore-netview-recovery /etc/sysctl.d/60-speedscore-netview.conf
# The recovery page's own folder (its certificate and password) is always removed; a new install makes new ones.
rm -rf /usr/local/lib/speedscore-netview /opt/speedscore-netview /var/lib/speedscore-netview-recovery
userdel speedscore-netview >/dev/null 2>&1 || true
userdel speedscore-netview-recovery >/dev/null 2>&1 || true
if [ "$purge" = yes ]; then
  rm -rf /var/lib/speedscore-netview /var/lib/speedscore-netview-system /etc/speedscore-netview
  echo "Speedscore Netview removed, with its results, login and settings."
else
  echo "Speedscore Netview removed. The results stay in /var/lib/speedscore-netview (run with --purge to delete them)."
fi
echo "Also remove the server on your account on speedscore.net (My Account -> Connected devices)."
