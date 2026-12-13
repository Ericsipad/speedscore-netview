# Speedscore Netview for Linux

Speedscore Netview links an Ubuntu server of yours to your Speedscore account. Once it is linked, the server pings
the addresses you monitor (also the ones inside your own network), keeps the results itself, reads your SNMP devices,
manages your TR-069 routers, reaches your networks through the VLANs and VPNs you set, can be a speed test point for your own tests and, if you choose, for visitors, and
keeps itself up to date.

**All services on this server are managed in your Speedscore web dashboard.** Nothing is set on the server
itself.

## For ISPs and network managers

- **Register your own ASN and IP ranges.** A network manager or an ISP registers its own AS number and IP ranges on
  speedscore.net. Users who visit from that network then automatically test against the most appropriate server, the
  one the ISP chooses and operates, which ensures the most accurate results.
- **Full visibility.** You see the metrics of the tests run from your own network.
- **Routers managed together.** Users can view and manage their own routers along with the ISP's technicians, with
  SNMP and TR-069 management options.
- **Price.** 10 devices can connect for free, and unlimited devices can connect for $10 a month on speedscore.net.
- **Free ISP account.** If an ISP is registered and users on its own ASN and IP ranges subscribe to the 180-day
  history and Personal VPN plan, the ISP's account is free once 10 such users have accumulated.
- **Home users.** Users can access their own home server if they install the Speedscore tool and the Personal
  WireGuard VPN host on a Windows or Mac PC in their home.

Read more at <https://speedscore.net/linux-server>. To register your ASN and IP ranges, sign in and open
<https://speedscore.net/my-account#isp-ranges>.

## What you need

- Ubuntu 24.04 LTS or newer, on x86_64 or arm64 (a small virtual machine is fine).
- Recommended: at least 1 CPU and 2 GB RAM for up to 500 IPs, and 2 CPUs for 500+ devices.
- A Speedscore account. Linking a server is free. 10 devices can connect for free (IP addresses, web checks, SNMP
  devices and TR-069 routers together); unlimited devices can connect for $10 a month on speedscore.net.

## Install

On the server, run this one line:

```
curl -fsSL https://raw.githubusercontent.com/Ericsipad/speedscore-netview/main/install.sh | sudo bash
```

It downloads the programs for your machine from this repository's `bin` folder, checks that the release carries
Speedscore's signature, installs the services and starts them. If the ufw firewall is on, it opens UDP port 51820 for
the Personal VPN and TCP port 8443 for the recovery service; the program then keeps its own ports allowed in ufw by
itself (see [IP addresses](#ip-addresses)). At the end it shows the server's public IP and its link key.

## Set up

1. The install command ends by showing the server's public IP and a link key (NV-XXXX-XXXX-XXXX) that works for 5
   minutes. `sudo speedscore-netview setup` shows a new one at any time.
2. On speedscore.net, signed in, open **My Account → Connected devices → Add a server** and type the key, a name for
   the server, its public IP and the city it is in.
3. The command says when the server is linked. That is all: everything else is set on speedscore.net.

Nothing is set on the server itself. Its address blocks and their VPNs, device logins, network scan, CPU, memory,
disk and ports are all on its page on speedscore.net (**Linux server**).

## Recovery

Looking after the server when something is wrong is done on speedscore.net too: open the server's page there,
**Backup**, **Recovery**. It works also while the server's monitoring service is down, because the server runs a
second small service for it (`speedscore-netview-recovery`, TCP port 8443).

- **What it shows.** Whether the server can be reached, the versions of its parts, and a list of checks, each one
  passed, a warning or failed, with what to do about it.
- **What it can do** (each asks you to confirm): restart the monitoring service, check for updates, repair the
  install, go back to the version before, save an encrypted backup, restore one, and download a report for support
  with passwords and keys left out.
- **Who can use it.** Only the owner of the server, signed in on speedscore.net. The recovery service has no page, no
  password and no login of its own. It answers one thing: a request that Speedscore signed for this one server, good
  for 30 seconds and usable once. The server holds only Speedscore's public key, so nobody else can make such a
  request, and anything else that knocks on the port gets no information about the server. A server that is not
  linked to an account answers nobody.
- **HTTPS only.** Speedscore accepts exactly the certificate your server reported over its own link, and no other.
  `sudo speedscore-netview-recovery fingerprint` shows its SHA-256 fingerprint; the Recovery section on speedscore.net
  shows the same one.
- **What it needs.** TCP port 8443 of the server's public IP open from the internet (see
  [IP addresses](#ip-addresses)), and speedscore.net. With either of them away, the same actions are on the server's
  console: `sudo speedscore-netview-recovery status`, and `sudo speedscore-netview-recovery system diagnose`,
  `repair`, `update` or `rollback`.

## Updates

The server updates itself (you can switch that off on speedscore.net) and **Update now** on its page there does it
at once. An update is checked against Speedscore's signature before anything is changed. The version that ran before
is kept: if the new version does not start or does not come up healthy, the server goes back to it by itself and
tells you so on speedscore.net. A version that failed twice is not tried again until you ask.

## Backups

Under **Recovery** on speedscore.net, **Save backup** makes one file with everything the server needs to be itself again: its
link to your account, settings, saved logins, VPN users and keys, routers' data and the results history. The file is
encrypted on the server with a passphrase you choose and downloads to your computer; no copy stays on the server or
at Speedscore. Without the passphrase nobody can open it, so keep both safe.

**Restore** shows what is in a backup file before anything is changed, saves the server's present state first, and
puts that back by itself if the restored server does not come up. A backup can be restored on the same server or on
a new one that replaces it.

With Premium, the server also backs itself up to Speedscore once a day, and the backups of the last 14 days are kept:
**Backup** on speedscore.net lists them, each with **Restore**. If the machine is lost, install on a new one and pick
the lost server under **Replace a lost server** when you link it; its latest backup is restored by itself.

## IP addresses

How to set up the server's public IP addresses so that speed tests and the Personal VPN work on them.

### 1. One address (most servers)

Nothing to do. The address your provider put on the server's network port is found by itself. Use it as the server's
IP when you link the server on speedscore.net.

Check which addresses the server has:

```
ip -4 addr
```

### 2. More addresses: type the range on speedscore.net

If your provider gave the server more addresses, for example a /27 and a /29, you do not need to edit any file on the
server:

1. On speedscore.net open **My Account → Linux server → your server → IP addresses and ports**.
2. Under **IP ranges of this server**, type each range the way your provider wrote it, for example `203.0.113.32/27`,
   and press **Add range**. One single address works too (`203.0.113.40`).
3. Within a minute the server puts every address of the range on its network port and each one shows in the list
   under the ranges.

A range can be a /24 (256 addresses) or smaller, public addresses only, 512 addresses in all. Add a bigger block as
several /24 ranges. Type only ranges your provider gave to this server.

What the server does with a range:

- A range your provider **routes to the server** (the usual way for an extra /29 or /27): every address of it is
  used.
- The range **the server's own address is in**: the first and the last address of that network and the gateway are
  left out, because they can never be the server's.
- The addresses are added to the network port of the default route. They are added again when the server starts,
  and taken off again when you remove the range on speedscore.net.

If you already set the addresses yourself (netplan), that works the same: the server finds every public address on
its ports by itself, every 5 seconds. Example for `/etc/netplan/60-more-ips.yaml`, then `sudo netplan apply`:

```
network:
  version: 2
  ethernets:
    eth0:
      addresses:
        - 203.0.113.33/32
        - 203.0.113.34/32
```

### 3. Choose what each address is for

Every address in the list has a drop-down. A new address is set to **All**.

| Choice | The address is used for |
|---|---|
| **All** | Speed tests and connections to the Personal VPN. |
| **Speed tests** | Speed tests only. Each test is spread over two addresses with 10 ports on each. |
| **VPN use** | Only connections to the Personal VPN (UDP 51820). |
| **One VPN user (1:1)** | One Personal VPN user has the whole address for itself: everything that user sends leaves from it, and everything that arrives for it goes to that user. |
| **Off** | Speedscore uses it for nothing. |

On an address that is not for VPN use the VPN port gives no answer. The address the server is linked with (the IP on your account) always stays **All**.
SSH and your other programs on the server are never touched.

Each extra address gets its own name for browsers, `ip-203-0-113-33.<your server's name>`, and the server's
certificate covers those names. Nothing to set up for that.

### 4. Firewalls

The server keeps its own small firewall table (nftables, table `speedscore_netview`): a speed test port answers only
the one visitor whose test is running, only for that test (60 seconds at most), and gives no answer to anyone else.
It changes no other firewall rule.

- **ufw on the server.** If ufw is on, the server keeps its ports allowed in it by itself: your speed test ports (TCP
  and UDP), the Personal VPN's port and the port of its recovery service. The rules carry a comment that starts with
  `Speedscore Netview`, and only those are ever changed or removed; a rule of your own stays yours.
- **Another firewall on the server** (your own iptables or nftables rules, firewalld): allow the ports below
  yourself.
- **Your provider's firewall** (a cloud firewall or security group, for example a DigitalOcean Cloud Firewall, or the
  firewall of a router in front of the server). The server cannot change it. Allow these inbound, to every address of
  the server:

  | Port | For |
  |---|---|
  | Your **public speed test ports**, TCP and UDP (the list on your account, 50 or more) | Speed tests |
  | UDP 51820 | The Personal VPN, when you use it |
  | TCP 8443 | Recovery from speedscore.net (it answers only requests signed by Speedscore for this server) |

  Port 80 is not needed: the server's certificate is proven over DNS.

  After that, press **Check ports** on the server's card on speedscore.net: it tells you whether your public ports can
  be reached from the internet.

### 5. Addresses that are not on the server itself

Some providers keep a public address on their own router and pass its traffic on to a private address of the server
(DigitalOcean **Reserved IPs**, AWS Elastic IPs, any 1:1 NAT or port forward on a router). Such an address is not on
the server's network port:

- Do not type it as a range.
- Link the server with the public address its own connections leave from. On the server, `curl -4 https://ifconfig.co`
  shows it. On a DigitalOcean droplet that is the droplet's own public IPv4 address, not the Reserved IP.
- A server that has only a private address on its port (it sits behind a router) still works with its one public
  address: forward your speed test ports (TCP and UDP) and UDP 51820 on the router to the server.

Only IPv4 addresses are used for the list. The server's link to Speedscore works over IPv4.

## Network scan (Auto Map)

The **Network scan** tab of the server's page on speedscore.net maps your network: ping + ARP sweep → SNMP/LLDP/MAC
tables → MikroTik + UNMS/UISP APIs → build tree. Enter the address blocks on the **Monitoring** tab, the core router
and the read-only logins of your devices on **Network scan**, make the site, then press **Scan now**. The map opens
on speedscore.net.

- Only the blocks you enter are scanned, under the probe rate you set, and every call to a device is a read.
- Your device logins (SNMP, MikroTik, Ubiquiti, SSH) are typed on speedscore.net, sent to your Linux server once over
  its encrypted link and stored encrypted on that machine only. Speedscore does not store them and they are never
  shown again.
- The scan opens no port. The server connects out to Speedscore over TLS 1.3.

## Address blocks and their VPN

On the **Monitoring** tab of the server's page on speedscore.net each row is one block: an IP address or a range, the
VPN type, and that VPN's connection settings.

- No VPN: the server reaches the block on its own network connection. Under "VLAN and scan options" you can give it a
  VLAN ID and an address and the server makes the VLAN on its network connection; many VLANs can share one connection.
- With a VPN (WireGuard, L2TP/IPsec, IKEv2, OpenVPN, SSTP or PPTP, as on MikroTik and other commercial routers): type
  its connection settings on the same row. Each block can have its own, different VPN. The server connects, keeps the
  connection up and connects again when it drops. A block can also use a VLAN inside the VPN: over a VXLAN link to the
  router, or on an OpenVPN TAP tunnel.
- Only your blocks are routed into a VPN; the server's own internet connection and DNS stay as they are.
- VPN logins are sent to your server once and stored encrypted there. Speedscore does not store them.

## Ports

- 51820 (UDP): the Personal VPN, when you switch it on for this server on speedscore.net (Connection stats, Personal
  VPN). Your phones and laptops connect to it with the official WireGuard app: create a VPN user on that page and
  scan its QR code. The WireGuard server runs inside the program as the service user; it adds no network adapter and
  changes no routing or firewall rule. Open the port in your provider's firewall (cloud "security group") too. If
  another program already uses 51820 the next free port is used; the page shows which.
- 8443 (TCP): the recovery service that speedscore.net talks to (HTTPS, signed requests only). It cannot be one of
  your speed test ports.
- Speed test ports: the ones you choose on your account. The server only listens on them while a test runs, only for
  the visitor who started it. With ufw on the server they are allowed by the program itself; in your provider's
  firewall or your router you open them (TCP and UDP). See [IP addresses](#ip-addresses), part 4.

## Uninstall

```
curl -fsSL https://raw.githubusercontent.com/Ericsipad/speedscore-netview/main/uninstall.sh | sudo bash
```

The results stay in `/var/lib/speedscore-netview`; add `-s -- --purge` after `bash` to delete them too. Also remove
the server on your account.

## TR-069: what the server installs by itself

When you switch TR-069 on at speedscore.net, the server downloads and runs three more programs in its own folder
(`/var/lib/speedscore-netview/acs`). You do nothing: it takes about a minute and the TR-069 page shows when it is
ready.

| Program | From | License |
|---|---|---|
| GenieACS 1.2.16 (talks to the routers) | registry.npmjs.org | AGPL-3.0, <https://github.com/genieacs/genieacs> |
| Node.js 24 (runs GenieACS) | nodejs.org | MIT |
| MongoDB Community 8.0 (GenieACS's database) | fastdl.mongodb.org | SSPL |

They are used exactly as their makers release them, unchanged, and each download is checked against a known
checksum. They listen inside the server only; routers still reach the server on its one TR-069 port over HTTPS.
TR-069 needs about 1 GB of free memory and 2 GB of free disk, and a processor from 2011 or newer (x86_64 with AVX;
on ARM a Raspberry Pi 5 or a cloud ARM server, not a Raspberry Pi 4). Servers that do not use TR-069 install none
of this.

## What this repository holds

Only the install and uninstall scripts, these instructions, the license and, in `bin`, the ready-built programs for
x86_64 and arm64 (`speedscore-netview-*`, the monitoring service, and `speedscore-netview-recovery-*`, the recovery
service and the installer), `release.json`, which names the current version and each program's checksum so linked servers update
themselves, and `release.json.sig`, Speedscore's signature over that list. There is no source code here.

## License

Speedscore Netview is proprietary. It is free to install and use, also commercially, by a single company to connect
its own networks with Speedscore network management. It may not be resold, redistributed or edited. See `LICENSE`.
