#!/usr/bin/env bash
# Speedscore Netview for Linux: install on Ubuntu (24.04 LTS or newer; x86_64 or arm64).
#
#   curl -fsSL https://raw.githubusercontent.com/Ericsipad/speedscore-netview/main/install.sh | sudo bash
#
# It ends by showing this server's public IP and the link key to type on speedscore.net (My Account -> Connected
# devices -> Add a server). The server has no page of its own: every setting is made on speedscore.net.
set -euo pipefail

# The public GitHub repository the program is downloaded from (its bin/ folder).
REPO="Ericsipad/speedscore-netview"

RELEASE_URL="https://raw.githubusercontent.com/$REPO/main/bin"
USER_NAME=speedscore-netview
BIN_DIR=/opt/speedscore-netview/bin
BIN="$BIN_DIR/speedscore-netview"
STATE_DIR=/var/lib/speedscore-netview
CONF_DIR=/etc/speedscore-netview
UNIT=/etc/systemd/system/speedscore-netview.service
HELPER_DIR=/usr/local/lib/speedscore-netview
SUDOERS=/etc/sudoers.d/speedscore-netview

say() { printf '%s\n' "$*"; }
fail() { printf '\nSpeedscore Netview install: %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || fail "run it with sudo:  curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | sudo bash"

# Ubuntu 24.04 or newer only.
[ -r /etc/os-release ] || fail "this is not Ubuntu. Speedscore Netview runs on Ubuntu 24.04 LTS or newer."
. /etc/os-release
[ "${ID:-}" = ubuntu ] || fail "this is ${PRETTY_NAME:-not Ubuntu}. Speedscore Netview runs on Ubuntu 24.04 LTS or newer."
major="${VERSION_ID%%.*}"
[ "$major" -ge 24 ] 2>/dev/null || fail "this is $PRETTY_NAME. Speedscore Netview needs Ubuntu 24.04 LTS or newer."

case "$(uname -m)" in
  x86_64) ARCH=x86_64 ;;
  aarch64) ARCH=aarch64 ;;
  *) fail "this machine type ($(uname -m)) is not supported. Speedscore Netview runs on x86_64 and arm64." ;;
esac

say "Installing Speedscore Netview on $PRETTY_NAME ($ARCH)."

say "- system packages (WireGuard, the VPN programs, nftables, the SSH client)"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q >/dev/null
apt-get install -y -q curl sudo wireguard-tools nftables openssh-client iproute2 >/dev/null
# The VPN programs for off-net ranges (WireGuard is above). strongSwan and xl2tpd would listen for others as soon
# as they are installed; this program only ever dials out, so they are stopped here and started only while one of
# its VPNs needs them. A server that already ran one of them keeps it as it was.
had_swan=no; systemctl list-unit-files strongswan.service >/dev/null 2>&1 && systemctl is-enabled --quiet strongswan 2>/dev/null && had_swan=yes
had_l2tp=no; systemctl list-unit-files xl2tpd.service >/dev/null 2>&1 && systemctl is-enabled --quiet xl2tpd 2>/dev/null && had_l2tp=yes
DEBIAN_FRONTEND=noninteractive apt-get install -y -q openvpn strongswan-swanctl charon-systemd libcharon-extra-plugins libstrongswan-extra-plugins xl2tpd ppp pptp-linux sstp-client >/dev/null
# Stopped first, then disabled: on Ubuntu 24.04 "disable --now" left xl2tpd running when the disable half failed.
quiet_off() { systemctl stop "$1" >/dev/null 2>&1 || true; systemctl disable "$1" >/dev/null 2>&1 || true; }
[ "$had_swan" = yes ] || quiet_off strongswan
[ "$had_l2tp" = yes ] || { quiet_off xl2tpd; [ ! -x /etc/init.d/xl2tpd ] || /etc/init.d/xl2tpd stop >/dev/null 2>&1 || true; }
quiet_off openvpn
# Cloud kernels leave PPP encryption (PPTP) and VXLAN in a separate package.
{ modprobe -n ppp_mppe && modprobe -n vxlan; } >/dev/null 2>&1 || apt-get install -y -q "linux-modules-extra-$(uname -r)" >/dev/null 2>&1 || true

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
if [ -n "${SPEEDSCORE_NETVIEW_BINARY:-}" ]; then
  # The project's own CI installs the binary it just built.
  cp "$SPEEDSCORE_NETVIEW_BINARY" "$tmp/speedscore-netview"
else
  say "- downloading the program from github.com/$REPO"
  curl -fsSL "$RELEASE_URL/speedscore-netview-$ARCH" -o "$tmp/speedscore-netview" || fail "the download failed."
  curl -fsSL "$RELEASE_URL/speedscore-netview-$ARCH.sha256" -o "$tmp/sum" || fail "the checksum download failed."
  want="$(cut -d' ' -f1 "$tmp/sum")"
  have="$(sha256sum "$tmp/speedscore-netview" | cut -d' ' -f1)"
  [ "$want" = "$have" ] || fail "the downloaded program does not match its checksum; nothing was installed."
fi
[ "$(head -c 4 "$tmp/speedscore-netview" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || fail "the downloaded file is not a Linux program."

say "- unprivileged pings (ICMP datagram sockets for every user, as Ubuntu ships it)"
printf 'net.ipv4.ping_group_range = 0 2147483647\n' > /etc/sysctl.d/60-speedscore-netview.conf
sysctl -q -p /etc/sysctl.d/60-speedscore-netview.conf

say "- the service user and folders"
id "$USER_NAME" >/dev/null 2>&1 || useradd --system --home-dir "$STATE_DIR" --no-create-home --shell /usr/sbin/nologin "$USER_NAME"
# The program lives in a folder the service user owns, so the service can update itself.
install -d -m 755 -o "$USER_NAME" -g "$USER_NAME" /opt/speedscore-netview "$BIN_DIR"
install -m 755 -o "$USER_NAME" -g "$USER_NAME" "$tmp/speedscore-netview" "$BIN.new"
mv -f "$BIN.new" "$BIN"
ln -sf "$BIN" /usr/local/bin/speedscore-netview
install -d -m 700 -o "$USER_NAME" -g "$USER_NAME" "$STATE_DIR"
install -d -m 755 "$CONF_DIR"
[ -f "$CONF_DIR/config.toml" ] || printf '# Speedscore Netview. Every setting is made on speedscore.net; this file only says where Speedscore is.\napi_url = "https://api.speedscore.net"\n' > "$CONF_DIR/config.toml"
chmod 644 "$CONF_DIR/config.toml"

say "- the VPN helper (the VPNs of off-net ranges on the Auto Map tab)"
install -d -m 755 "$HELPER_DIR"
install -d -m 700 /etc/speedscore-netview/vpn
rm -f "$HELPER_DIR/wg-helper"
# Written beside the old one and moved into place: an update runs this script from the old helper, which must keep
# its own file until it ends.
cat > "$HELPER_DIR/net-helper.new" <<'HELPER'
#!/bin/sh
# Speedscore Netview: starts and stops the VPNs that need root programs (L2TP/IPsec, IKEv2, SSTP, PPTP) for the
# ranges typed on the Auto Map tab. Root-owned; the service user may run only this (see
# /etc/sudoers.d/speedscore-netview), and only with the verbs below. The service hands over one small file of
# values; every value is checked here again before it is written into a config, so nothing the service user (or
# anyone who took it over) sends can run a command as root.
set -eu
VERSION=3
SRC=/var/lib/speedscore-netview/reach
ETC=/etc/speedscore-netview/vpn
UNIT=speedscore-netview-vpn
OWN=/etc/speedscore-netview/own-strongswan
PATH=/usr/sbin:/usr/bin:/sbin:/bin

die() { echo "$1" >&2; exit "${2:-2}"; }
verb="${1:-}"
name="${2:-}"
[ "$verb" = version ] && { echo "$VERSION"; exit 0; }
# Through sudo (the service user) only up, down, log, ports and upgrade; run, clean and upgrade-run belong to systemd.
if [ -n "${SUDO_USER:-}" ]; then case "$verb" in up|down|log|ports|upgrade) ;; *) die "not allowed" ;; esac; fi
# upgrade: brings this server's system parts (this helper, the systemd units, the packages, the firewall rules) to
# the newest release, so nobody has to run the install command again. It takes no value from the service: it runs
# the install script of the public repository, from the fixed HTTPS address below, in a unit of its own (the script
# restarts the service). Answers started or running.
if [ "$verb" = upgrade ]; then
  systemctl is-active --quiet speedscore-netview-upgrade.service && { echo running; exit 0; }
  systemctl reset-failed speedscore-netview-upgrade.service >/dev/null 2>&1 || true
  systemd-run --quiet --collect --no-block --unit=speedscore-netview-upgrade "$0" upgrade-run >/dev/null 2>&1 || die "the upgrade could not start"
  echo started
  exit 0
fi
if [ "$verb" = upgrade-run ]; then
  FAILED=/var/lib/speedscore-netview/upgrade-failed
  dir=$(mktemp -d /run/speedscore-netview-upgrade.XXXXXX)
  trap 'rm -rf "$dir"' EXIT
  if curl -fsSL --proto '=https' --max-time 120 https://raw.githubusercontent.com/Ericsipad/speedscore-netview/main/install.sh -o "$dir/install.sh" 2>"$dir/log" \
    && SPEEDSCORE_NETVIEW_UPGRADE=1 bash "$dir/install.sh" >"$dir/log" 2>&1; then
    rm -f "$FAILED"
    exit 0
  fi
  tail -n 3 "$dir/log" | tr '\n' ' ' | cut -c1-300 > "$FAILED"
  chown speedscore-netview:speedscore-netview "$FAILED"
  chmod 600 "$FAILED"
  exit 1
fi
# ports: keeps the ports the service answers on allowed in the ufw firewall (the account's speed test ports and the
# Personal VPN's port). The service writes the list; only lines of the form "tcp 40000" or "udp 40000:40049" are
# used, and only rules with the comment below are ever removed. Answers active, inactive (ufw is off) or none.
if [ "$verb" = ports ]; then
  LIST=/var/lib/speedscore-netview/firewall-ports
  MARK='Speedscore Netview ports'
  command -v ufw >/dev/null 2>&1 || { echo none; exit 0; }
  ufw status 2>/dev/null | grep -q '^Status: active' || { echo inactive; exit 0; }
  [ -f "$LIST" ] && [ ! -L "$LIST" ] || die "no port list"
  want=$(grep -E '^(tcp|udp) [0-9]{1,5}(:[0-9]{1,5})?$' "$LIST" | head -n 400 | sort -u || true)
  have=$(ufw show added 2>/dev/null | sed -n "s/^ufw allow \\([0-9:]*\\)\\/\\(tcp\\|udp\\) comment '$MARK'\$/\\2 \\1/p" | sort -u)
  printf '%s\n' "$have" | while read -r proto port; do
    [ -n "$proto" ] || continue
    printf '%s\n' "$want" | grep -qx "$proto $port" || ufw delete allow "$port/$proto" >/dev/null 2>&1 || true
  done
  printf '%s\n' "$want" | while read -r proto port; do
    [ -n "$proto" ] || continue
    printf '%s\n' "$have" | grep -qx "$proto $port" || ufw allow "$port/$proto" comment "$MARK" >/dev/null
  done
  echo active
  exit 0
fi
# The whole word is checked (grep works line by line, and a name could carry a line break).
case "$name" in nv?*) ;; *) die "bad name" ;; esac
case "$name" in *[!a-z0-9]*) die "bad name" ;; esac
[ "${#name}" -le 13 ] || die "bad name"
conf="$ETC/$name.conf"

get() { sed -n "s/^$1=//p" "$2" | head -n 1; }
unb64() { v=$(get "$1" "$2"); [ -z "$v" ] || printf '%s' "$v" | base64 -d 2>/dev/null; }
# A value for a quoted word in a pppd options file.
quoted() { printf '%s' "$1" | sed 's/[\\"]/\\&/g'; }
hex() { printf '%s' "$1" | od -An -v -tx1 | tr -d ' \n'; }
plain_text() { [ -n "$1" ] && [ "${#1}" -le 256 ] || return 1; case "$1" in *[[:cntrl:]]*) return 1 ;; esac; }

# Reads and checks one file of values. Sets: type server port user password psk remote_id local_id ts ca any_cert.
load() {
  f="$1"
  type=$(get type "$f"); server=$(get server "$f"); port=$(get port "$f")
  remote_id=$(get remote_id "$f"); local_id=$(get local_id "$f"); ts=$(get ts "$f"); any_cert=$(get any_cert "$f")
  user=$(unb64 user_b64 "$f"); password=$(unb64 password_b64 "$f"); psk=$(unb64 psk_b64 "$f"); ca=$(unb64 ca_b64 "$f")
  case "$type" in l2tp|ikev2|sstp|pptp) ;; *) die "bad type" ;; esac
  printf '%s' "$server" | grep -Eq '^[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$' || die "bad server"
  [ -z "$port" ] || { printf '%s' "$port" | grep -Eq '^[0-9]{1,5}$' && [ "$port" -ge 1 ] && [ "$port" -le 65535 ]; } || die "bad port"
  case "$remote_id$local_id" in *[!A-Za-z0-9@._:-]*) die "bad identity" ;; esac
  [ "${#remote_id}" -le 128 ] && [ "${#local_id}" -le 128 ] || die "bad identity"
  [ -z "$ts" ] || printf '%s\n' "$ts" | grep -Eq '^(([0-9]{1,3}\.){3}[0-9]{1,3}/[0-9]{1,2}(,|$))+$' || die "bad ranges"
  case "$any_cert" in ""|0|1) ;; *) die "bad value" ;; esac
  [ -z "$user" ] || plain_text "$user" || die "bad user"
  [ -z "$password" ] || plain_text "$password" || die "bad password"
  [ -z "$psk" ] || plain_text "$psk" || die "bad key"
  if [ -n "$ca" ]; then
    [ "${#ca}" -le 16384 ] || die "bad certificate"
    printf '%s\n' "$ca" | LC_ALL=C grep -Evq '^(-----(BEGIN|END) CERTIFICATE-----|[A-Za-z0-9+/=]*)\r?$' && die "bad certificate"
  fi
  case "$type" in
    l2tp) [ -n "$user" ] && [ -n "$password" ] && [ -n "$psk" ] || die "login missing" ;;
    sstp|pptp) [ -n "$user" ] && [ -n "$password" ] || die "login missing" ;;
    ikev2) [ -n "$ts" ] || die "ranges missing"
           if [ -n "$psk" ]; then [ -z "$user$password" ] || die "bad login"; else [ -n "$user" ] && [ -n "$password" ] || die "login missing"; fi ;;
  esac
}

# The server's IPv4 address now (a name is looked up at every start, so a changed address is followed).
resolve() {
  if printf '%s' "$server" | grep -Eq '^([0-9]{1,3}\.){3}[0-9]{1,3}$'; then echo "$server"; return; fi
  getent ahostsv4 "$server" | awk 'NR==1 { print $1 }'
}

ipsec_start() {
  if ! systemctl is-active --quiet strongswan; then
    # strongSwan runs only while a VPN of this program needs it.
    [ -e "$OWN" ] || systemctl is-enabled --quiet strongswan 2>/dev/null || touch "$OWN"
    systemctl start strongswan
  fi
  i=0
  while ! swanctl --stats >/dev/null 2>&1; do
    i=$((i + 1)); [ "$i" -le 20 ] || die "strongSwan did not start" 1
    sleep 0.5
  done
}

ipsec_clean() {
  [ -e "/etc/swanctl/conf.d/$name.conf" ] || [ -e "/etc/swanctl/x509ca/$name.pem" ] || return 0
  rm -f "/etc/swanctl/conf.d/$name.conf" "/etc/swanctl/x509ca/$name.pem"
  if systemctl is-active --quiet strongswan; then
    swanctl --terminate --ike "$name" --force --timeout 5 >/dev/null 2>&1 || true
    swanctl --load-all --noprompt >/dev/null 2>&1 || true
    if [ -e "$OWN" ] && ! ls /etc/swanctl/conf.d/nv*.conf >/dev/null 2>&1; then
      systemctl stop strongswan || true
      rm -f "$OWN"
    fi
  fi
}

ppp_common() {
  cat <<EOF
name "$(quoted "$user")"
password "$(quoted "$password")"
ifname $name
ipparam $name
linkname $name
noauth
nodefaultroute
noipdefault
refuse-eap
refuse-pap
refuse-chap
refuse-mschap
noccp
nobsdcomp
nodeflate
novj
mtu 1400
mru 1400
lcp-echo-interval 15
lcp-echo-failure 4
EOF
}

case "$verb" in
  up)
    src="$SRC/$name.conf"
    [ -f "$src" ] && [ ! -L "$src" ] || die "no file" 3
    umask 077
    mkdir -p "$ETC"
    cp "$src" "$conf.new"
    rm -f "$src"
    (load "$conf.new") || { rm -f "$conf.new"; exit 2; }
    mv "$conf.new" "$conf"
    systemctl reset-failed "$UNIT@$name" 2>/dev/null || true
    systemctl restart --no-block "$UNIT@$name"
    ;;
  down)
    systemctl stop "$UNIT@$name" 2>/dev/null || true
    rm -f "$conf"
    ;;
  log)
    journalctl -u "$UNIT@$name" -n 40 --no-pager -o cat 2>/dev/null | cut -c1-300
    ;;
  clean)
    # After the unit stopped (ExecStopPost): what `run` wrote.
    rm -f "$ETC/$name.ppp" "$ETC/$name.ca" "$ETC/$name.xl2tpd"
    rm -rf "/run/speedscore-netview/$name"
    ipsec_clean
    ;;
  run)
    # Inside the unit, in the foreground; systemd starts it again when it ends (the connection dropped).
    [ -f "$conf" ] || die "no file" 3
    load "$conf"
    umask 077
    ip=$(resolve)
    [ -n "$ip" ] || die "could not resolve $server" 1
    run="/run/speedscore-netview/$name"
    mkdir -p "$run"
    case "$type" in
      pptp)
        { echo "pty \"pptp $ip --nolaunchpppd\""; ppp_common; echo "require-mppe-128"; echo "nodetach"; } | grep -v '^noccp$' > "$ETC/$name.ppp"
        exec pppd file "$ETC/$name.ppp"
        ;;
      sstp)
        opts="--ipparam $name --nolaunchpppd"
        [ "$any_cert" = 1 ] && opts="$opts --cert-warn"
        if [ -n "$ca" ]; then printf '%s\n' "$ca" > "$ETC/$name.ca"; opts="$opts --ca-cert $ETC/$name.ca"; fi
        mkdir -p /var/run/sstpc
        { echo "pty \"sstpc $opts $server${port:+:$port}\""; ppp_common
          echo "plugin sstp-pppd-plugin.so"; echo "sstp-sock /var/run/sstpc/sstpc-$name"; echo "nodetach"; } > "$ETC/$name.ppp"
        exec pppd file "$ETC/$name.ppp"
        ;;
      l2tp)
        # IPsec (IKEv1, pre-shared key, transport mode) around L2TP; xl2tpd on a port of its own. xl2tpd carries
        # the packets itself ("force userspace"): the kernel's L2TP module is not in every cloud kernel, and Ubuntu's
        # 6.8 kernel crashed in it when a tunnel was taken down (lab, 2026-12-04).
        lport=$((17000 + $(printf '%s' "$name" | cksum | cut -d' ' -f1) % 1000))
        cat > "/etc/swanctl/conf.d/$name.conf" <<EOF
connections {
  $name {
    version = 1
    remote_addrs = $ip
    proposals = aes256-sha256-modp2048,aes256-sha1-modp2048,aes128-sha1-modp2048,aes256-sha1-modp1024,aes128-sha1-modp1024,3des-sha1-modp1024
    dpd_delay = 30s
    local { auth = psk }
    remote { auth = psk }
    children {
      $name {
        mode = transport
        local_ts = dynamic[udp/$lport]
        remote_ts = dynamic[udp/1701]
        esp_proposals = aes256-sha256,aes256-sha1,aes128-sha1,3des-sha1
        start_action = trap
        dpd_action = restart
      }
    }
  }
}
secrets {
  ike-$name {
    id = $ip
    secret = 0x$(hex "$psk")
  }
}
EOF
        ipsec_start
        swanctl --load-all --noprompt >/dev/null
        { echo "ipcp-accept-local"; echo "ipcp-accept-remote"; ppp_common; } > "$ETC/$name.ppp"
        cat > "$ETC/$name.xl2tpd" <<EOF
[global]
port = $lport
access control = no
force userspace = yes
[lac $name]
lns = $ip
pppoptfile = $ETC/$name.ppp
length bit = yes
autodial = yes
redial = yes
redial timeout = 10
EOF
        exec xl2tpd -D -c "$ETC/$name.xl2tpd" -p "$run/xl2tpd.pid" -C "$run/control"
        ;;
      ikev2)
        if [ -n "$ca" ]; then printf '%s\n' "$ca" > "/etc/swanctl/x509ca/$name.pem"; fi
        if [ -n "$psk" ]; then
          # A router names itself by its address unless it is told otherwise.
          local_auth="auth = psk${local_id:+
      id = $local_id}"
          remote_auth="auth = psk
      id = ${remote_id:-$ip}"
          secret="ike-$name {
    id-1 = ${remote_id:-$ip}
    ${local_id:+id-2 = $local_id}
    secret = 0x$(hex "$psk")
  }"
        else
          local_auth="auth = eap-mschapv2
      eap_id = \"$(quoted "$user")\"${local_id:+
      id = $local_id}"
          remote_auth="auth = pubkey
      id = ${remote_id:-$server}"
          secret="eap-$name {
    id = \"$(quoted "$user")\"
    secret = 0x$(hex "$password")
  }"
        fi
        cat > "/etc/swanctl/conf.d/$name.conf" <<EOF
connections {
  $name {
    version = 2
    remote_addrs = $ip
    vips = 0.0.0.0
    proposals = aes256-sha256-modp2048,aes256-sha256-ecp256,aes128-sha256-modp2048,aes256-sha1-modp2048,aes128-sha1-modp2048,aes256-sha1-modp1024,default
    dpd_delay = 30s
    keyingtries = 0
    local {
      $local_auth
    }
    remote {
      $remote_auth
    }
    children {
      $name {
        remote_ts = $ts
        esp_proposals = aes256-sha256-modp2048,aes256-sha1-modp2048,aes128-sha1-modp2048,aes256-sha256,aes256-sha1,aes128-sha1,default
        dpd_action = restart
        close_action = start
      }
    }
  }
}
secrets {
  $secret
}
EOF
        ipsec_start
        swanctl --load-all --noprompt >/dev/null
        # Held up from here: asked for again whenever it is not there.
        while :; do
          if ! swanctl --list-sas --ike "$name" 2>/dev/null | grep -q INSTALLED; then
            swanctl --initiate --child "$name" --timeout 30 2>&1 | tail -n 12 || true
          fi
          sleep 15
        done
        ;;
    esac
    ;;
  *) die "usage: net-helper version | ports | upgrade | up|down|log <name>" ;;
esac
exit 0
HELPER
chown root:root "$HELPER_DIR/net-helper.new"
chmod 755 "$HELPER_DIR/net-helper.new"
mv -f "$HELPER_DIR/net-helper.new" "$HELPER_DIR/net-helper"
cat > /etc/systemd/system/speedscore-netview-vpn@.service <<'VPNUNIT'
[Unit]
Description=Speedscore Netview VPN %i (a VPN this server dials to reach an off-net range)
After=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/lib/speedscore-netview/net-helper run %i
ExecStopPost=/usr/local/lib/speedscore-netview/net-helper clean %i
Restart=always
RestartSec=8
VPNUNIT
# The helper checks its own words (newer sudo allows no wildcards in a rule's arguments).
printf '%s ALL=(root) NOPASSWD: %s/net-helper\n' "$USER_NAME" "$HELPER_DIR" > "$SUDOERS.tmp"
chmod 440 "$SUDOERS.tmp"
visudo -cf "$SUDOERS.tmp" >/dev/null || { rm -f "$SUDOERS.tmp"; fail "the sudo rule for the VPN helper was refused by visudo."; }
mv -f "$SUDOERS.tmp" "$SUDOERS"

say "- the service"
cat > "$UNIT" <<'UNITFILE'
[Unit]
Description=Speedscore Netview (links this server to your Speedscore account)
Documentation=https://github.com/Ericsipad/speedscore-netview
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=speedscore-netview
Group=speedscore-netview
ExecStart=/opt/speedscore-netview/bin/speedscore-netview run
# A self-update replaces the program and exits; systemd then starts the new one.
Restart=always
RestartSec=5
# nftables: the speed test ports are opened for the visitor's IP only, while the test runs.
# Without a test they give no answer to anyone.
# Auto Map: the ARP sweep of the ranges you enter (raw sockets), their VLAN sub-interfaces, routes and the
# WireGuard and OpenVPN tunnels of off-net ranges.
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_RAW
Environment=SPEEDSCORE_NETVIEW_CONFIG=/etc/speedscore-netview/config.toml
Environment=SPEEDSCORE_NETVIEW_STATE=/var/lib/speedscore-netview
ProtectHome=true
PrivateTmp=true
UMask=0077

[Install]
WantedBy=multi-user.target
UNITFILE
systemctl daemon-reload
systemctl enable speedscore-netview.service >/dev/null 2>&1
systemctl restart speedscore-netview.service

if ufw status 2>/dev/null | grep -q '^Status: active'; then
  # Versions before 0.1.17 had a setup page on port 8443: the server has none now, so its port is closed again.
  ufw delete allow 8443/tcp >/dev/null 2>&1 || true
  say "- opening port 51820 (UDP, the Personal VPN your phones connect to) in ufw"
  ufw allow 51820/udp comment 'Speedscore Netview Personal VPN' >/dev/null
fi

# An update from the website (net-helper upgrade) ends here: the server is linked already.
[ -z "${SPEEDSCORE_NETVIEW_UPGRADE:-}" ] || { say "Speedscore Netview is updated."; exit 0; }

say ""
say "Speedscore Netview is installed and running."
say "All services on this server are managed in your Speedscore web dashboard (speedscore.net)."
say ""
# The link key to type on speedscore.net: the service fetches it in its first seconds. `setup` shows it and waits
# until the server is linked (Ctrl+C stops the waiting; `sudo speedscore-netview setup` shows the key again).
for try in 1 2 3 4 5 6 7 8 9 10; do
  if speedscore-netview setup 2>/dev/null; then exit 0; fi
  sleep 3
done
speedscore-netview setup
