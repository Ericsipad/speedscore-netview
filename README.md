# Speedscore Netview for Linux

Speedscore Netview links an Ubuntu server of yours to your Speedscore account. Once it is linked, the server pings
the addresses you monitor (also the ones inside your own network), keeps the results itself, reads your SNMP devices,
manages your TR-069 routers, reaches your networks through the VLANs and VPNs you set, can be a speed test point for your own tests and, if you choose, for visitors, and
keeps itself up to date.

**All services on this server are managed in your Speedscore web dashboard.** The server has only a small page for
setup and status.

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

It downloads the program for your machine from this repository's `bin` folder, checks it, installs the service and
starts it. If the ufw firewall is on, it opens port 8443 for the setup page and UDP port 51820 for the Personal VPN;
the program then keeps its own ports allowed in ufw by itself (see [IP addresses](#ip-addresses)). At the end it prints
the page's address.

## Set up

1. Open the setup page in your browser: `https://<your server's IP>:8443`. The browser warns about the certificate the
   first time (it is the server's own); continue to the page.
2. Sign in with user **admin** and password **speedscore**.
3. Choose your own password (at least 10 characters). It stays on the server.
4. The page shows the server's public IP and a link key. On speedscore.net, signed in, open
   **My Account → Connected devices → Add a server** and type the key, a name for the server, its public IP and the
   city it is in.
5. The page then shows **Connected to Speedscore** and **Linked to an account**. That is all: everything else is set on
   speedscore.net.

The page also shows the server's CPU, memory, disk and the ports it uses for speed tests.

## IP addresses

How to set up the server's public IP addresses so that speed tests, the Personal VPN and the setup page work on them.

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
| **All** | Speed tests, connections to the Personal VPN and the setup page. |
| **Speed tests** | Speed tests only. Each test is spread over two addresses with 10 ports on each. |
| **VPN use** | Only connections to the Personal VPN (UDP 51820). |
| **Admin access** | Only the setup page (TCP 8443). |
| **One VPN user (1:1)** | One Personal VPN user has the whole address for itself: everything that user sends leaves from it, and everything that arrives for it goes to that user. |
| **Off** | Speedscore uses it for nothing. |

On an address that is not for admin access the setup page gives no answer, and on an address that is not for VPN use
the VPN port gives no answer. The address the server is linked with (the IP on your account) always stays **All**.
SSH and your other programs on the server are never touched.

Each extra address gets its own name for browsers, `ip-203-0-113-33.<your server's name>`, and the server's
certificate covers those names. Nothing to set up for that.

### 4. Firewalls

The server keeps its own small firewall table (nftables, table `speedscore_netview`): a speed test port answers only
the one visitor whose test is running, only for that test (60 seconds at most), and gives no answer to anyone else.
It changes no other firewall rule.

- **ufw on the server.** If ufw is on, the server keeps its ports allowed in it by itself: your speed test ports (TCP
  and UDP) and the Personal VPN's port. The rules carry the comment `Speedscore Netview ports`, and only those are
  ever changed. If your server was installed before version 0.1.16, run the install command once more to add this.
- **Another firewall on the server** (your own iptables or nftables rules, firewalld): allow the ports below
  yourself.
- **Your provider's firewall** (a cloud firewall or security group, for example a DigitalOcean Cloud Firewall, or the
  firewall of a router in front of the server). The server cannot change it. Allow these inbound, to every address of
  the server:

  | Port | For |
  |---|---|
  | Your **public speed test ports**, TCP and UDP (the list on your account, 50 or more) | Speed tests |
  | UDP 51820 | The Personal VPN, when you use it |
  | TCP 8443 | The setup page (you can close it again once the server is linked) |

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

Only IPv4 addresses are used for the list. The server's own page and its link to Speedscore work over IPv4.

## Auto Map

The **Auto Map** tab of the page (port 8443) maps your network: ping + ARP sweep → SNMP/LLDP/MAC tables → MikroTik +
UNMS/UISP APIs → build tree. Enter the ranges to scan, the core router and the read-only logins of your devices, press
**Link**, then **Scan now**. The map opens on speedscore.net.

- Only the ranges you enter are scanned, under the probe rate you set, and every call to a device is a read.
- Your device logins (SNMP, MikroTik, UISP) never leave your Linux server. They're stored encrypted on that machine
  only and are never uploaded to us.
- The Auto Map opens no port. The server connects out to Speedscore over TLS 1.3.

## VLANs and VPNs

On the Auto Map tab of the server's own page each IP range is **On net** or **Off net**.

- On net: the range is on the server's own network. Give it a VLAN ID and an address and the server makes the VLAN
  on its network connection; many VLANs can share one connection.
- Off net: the range is somewhere else. Add a VPN (WireGuard, L2TP/IPsec, IKEv2, OpenVPN, SSTP or PPTP, as on
  MikroTik and other commercial routers), type its login and choose it on the range. The server connects, keeps the
  connection up and connects again when it drops. A range can also use a VLAN inside the VPN: over a VXLAN link to
  the router, or on an OpenVPN TAP tunnel.
- Only your ranges are routed into a VPN; the server's own internet connection and DNS stay as they are.
- VPN logins are stored encrypted on your server and are never sent to Speedscore.
- A server installed before version 0.1.5 needs the install command run once more to add the VPN programs.

## Ports

- 8443 (TCP): the setup page. You can close it again in your firewall once the server is linked.
- 51820 (UDP): the Personal VPN, when you switch it on for this server on speedscore.net (Connection stats, Personal
  VPN). Your phones and laptops connect to it with the official WireGuard app: create a VPN user on that page and
  scan its QR code. The WireGuard server runs inside the program as the service user; it adds no network adapter and
  changes no routing or firewall rule. Open the port in your provider's firewall (cloud "security group") too. If
  another program already uses 51820 the next free port is used; the page shows which.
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

Only the install and uninstall scripts, these instructions, the license and, in `bin`, the ready-built program
(`speedscore-netview-x86_64`, `speedscore-netview-aarch64`, each with its `.sha256`, and `release.json`, which names
the current version so linked servers update themselves). There is no source code here.

## License

Speedscore Netview is proprietary. It is free to install and use, also commercially, by a single company to connect
its own networks with Speedscore network management. It may not be resold, redistributed or edited. See `LICENSE`.
