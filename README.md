sa-vpn-softether
================

SoftEther multi-protocol VPN server (SSL-VPN, L2TP/IPsec, OpenVPN, MS-SSTP,
L2TPv3, EtherIP over a single virtual hub) built from the pinned upstream
source and wired as a service.

Supported platforms (molecule-verified): Ubuntu 22.04/24.04, Debian
11/12, EL9, Alpine 3.19. systemd everywhere; Alpine uses OpenRC.

[![Build Status](https://github.com/softasap/sa-vpn-softether/workflows/CI/badge.svg?event=push)](https://github.com/softasap/sa-vpn-softether/actions?query=workflow%3ACI)

<!-- travis badge kept for history; CI now runs on GitHub Actions (.github/workflows/ci.yml) -->

Example of use: check box-example

Version policy
--------------

The role builds SoftEther from the official source releases. The legacy
pin `4.34-9745-beta` (2020.04.05, SoftEtherVPN_Stable configure/make
tree) was stale; since the boilerplate migration (2026-12-31) the role
pins **5.2.5192** (github tag; internal version 5.02.5192, released
2026-11-23) from the actively maintained
[SoftEtherVPN/SoftEtherVPN](https://github.com/SoftEtherVPN/SoftEtherVPN)
repository, verified by SHA-256 checksum of the source tarball
(`softether_checksum`) and asserted at verify time via a
`vpncmd ServerInfoGet` round-trip.

Build requirements are installed by the role (see upstream
`src/BUILD_UNIX.md`): cmake, gcc/g++, make, pkgconf, openssl, readline,
ncurses, zlib and libsodium (EPEL on EL9 provides libsodium-devel;
alpine builds with the upstream-documented `USE_MUSL=YES`).

Possible configuration:
```YAML

softether_option_securenat: true
softether_option_bridge: false

softether_location: /opt
# 5.x layout: the working directory (vpn_server.config, generated/,
# hamcore.se2) is libexec/softether/vpnserver under softether_location.
# The legacy 4.x flat layout /opt/vpnserver is gone upstream.
softether_home: "{{softether_location}}/libexec/softether/vpnserver"
softether_lang: en
softether_fqdn: "{{ansible_host}}"


# ============== IPSEC ===================
softether_option_ipsec: true
softether_ipsec_l2tp: yes
softether_ipsec_l2tpraw: yes
softether_ipsec_etherip: no
softether_ipsec_presharedkey: "zzz"
# /============== IPSEC ===================


# ============== OPENVPN ===================
softether_option_openvpn: true
softether_openvpn_port: 1194
softether_openvpn_config: "{{softether_home}}/generated/openvpn_config.zip"
# /============== OPENVPN ===================



# ============== Bridge ===================
softether_bridge_device: soft
softether_bridge_tap: no
# ============== /Bridge ===================


# ============== Users ===================
softether_vpn_users:
  - {
      name: "test",
      password: "test"
    }
# ============== /Users ===================

softether_sysctl_conf_lines:
  - {
      name: 'net.ipv4.ip_forward',
      value: '1'
    }

```

SECURITY note: the shipped defaults (hub users `test`/`test`, the IPsec
pre-shared key in `defaults/main.yml`) are historical sample values kept
for playbook compatibility. Scenario files embedding them are written
with `no_log` (passwords never land in run logs), but you MUST override
`softether_vpn_users` and `softether_ipsec_presharedkey` in real use.

Simple:

```YAML

vars:
     - my_softether_vpn_users:
        - {
            name: "my_user",
            password: "my_password"
          }

     - my_softether_ipsec_presharedkey: "[1KH;+r-X#cvhpv7Y6=#;[{u"

roles:

     - {
         role: "sa-vpn-softether",
         softether_vpn_users: "{{my_softether_vpn_users}}",
         softether_ipsec_presharedkey: "{{my_softether_ipsec_presharedkey}}"
       }

```


Advanced:

```YAML

vars:
     - my_softether_vpn_users:
        - {
            name: "my_user",
            password: "my_password"
          }

     - my_softether_ipsec_presharedkey: "[1KH;+r-X#cvhpv7Y6=#;[{u"

roles:
     - {
         role: "sa-vpn-softether",

         softether_vpn_users: "{{my_softether_vpn_users}}",
         softether_ipsec_presharedkey: "{{my_softether_ipsec_presharedkey}}"


         softether_option_securenat: true,
         softether_option_bridge: false,
         softether_fqdn: "{{ansible_host}}",


         # ============== IPSEC ===================
         softether_option_ipsec: true,
         softether_ipsec_l2tp: yes,
         softether_ipsec_l2tpraw: yes,
         softether_ipsec_etherip: no,
         # /============== IPSEC ===================


         # ============== OPENVPN ===================
         softether_option_openvpn: true,
         softether_openvpn_port: 1194,
         softether_openvpn_config: "{{softether_home}}/generated/openvpn_config.zip",
         # /============== OPENVPN ===================



         # ============== Bridge ===================
         softether_bridge_device: soft,
         softether_bridge_tap: no
         # ============== /Bridge ===================

       }

```

If you ever needed to setup vpnserver on your own on later stage:  

```
  softether_init_script: scenarios/dummy
```

Install layout (5.x)
--------------------

The role compiles SoftEther 5.x with CMake and installs under
`softether_location` (default `/opt`):

* real binaries + state: `/opt/libexec/softether/<component>/`
  (`vpnserver` working dir holds `vpn_server.config`, `generated/`,
  `scenarios/`, `hamcore.se2`)
* user wrappers on PATH after `option_add_to_path: true`:
  `/opt/bin/vpnserver`, `/opt/bin/vpncmd`
* source tree (build dir, role-managed): `/opt/src/SoftEtherVPN-<version>/`

Re-converge semantics (changed vs. legacy): the legacy role deleted
`vpn_server.config` and restarted the server on EVERY run, which wiped
operator changes and broke idempotence. The port builds/installs only
when the pinned version is absent (version stamp
`{{ softether_home }}/.softether_version`), and the unattended setup
scenario runs once, gated by
`{{ softether_home }}/generated/.setup_complete`. Re-runs leave a
running server untouched. Bumping `softether_version` triggers a
rebuild; to re-run the scenario setup, delete the marker file.

Services: on systemd platforms the role templates
`/etc/systemd/system/vpnserver.service` (legacy service name kept, unit
content ported to the 5.x `vpnserver execsvc` foreground interface with
the upstream hardening set; the `make install`-dropped upstream
`softether-vpnserver.service` remains disabled). On Alpine an OpenRC
unit `/etc/init.d/vpnserver` (supervise-daemon) is installed. The
legacy upstart init script is dropped — no supported platform runs
upstart.

Usage with ansible galaxy workflow
----------------------------------

If you installed the sa-vpn-softether role using the command


`
   ansible-galaxy install softasap.sa-vpn-softether
`

the role will be available in the folder library/softasap.sa-vpn-softether
Please adjust the path accordingly.

```YAML

     - {
         role: "softasap.sa-vpn-softether"
       }

```



Connecting to OpenVPN from client box
=====================================

If you executed last step of play, you have now cer file for ipsec + zip with openvpn configuration.

Once unpacked, ensure you have GUI ready for openvpn. If menu "Import saved vpn configuration" missing, proceed with


```bash
sudo apt install network-manager-openvpn network-manager-openvpn-gnome network-manager-pptp network-manager-vpnc
```

After logout/login or reboot you will have menu option "Import saved vpn configuration".

Import file named `yourhostname_l3.ovpn`

use your `user@vpn` , for example `test@vpn` followed by password, like `test` ;
If you have only one hub created, than you can use only username.


To troubleshoot you might use interactive session native ovpn client, like

`sudo openvpn --config my.ovpn`


Connecting to OpenVPN full story
================================

1. About Files
--------------

When you open the ZIP archive, the following files with the
structured-directory will be expanded.
Extract there files including sub-directory structure toward any destination
directory, and use parts according to your necessary.

< The Configuration File for L3 (IP Routing) >
  openvpn_remote_access_l3.ovpn

< The Configuration File for L2 (Ethernet Bridging) >
  openvpn_site_to_site_bridge_l2.ovpn

The extension ".ovpn" means a configuration file. You can specify the
configuration file into OpenVPN to initiate a VPN connection.


2. How Different between L3 and L2?
-----------------------------------

Use L3 (IP Routing) if you want to install OpenVPN on the normal computer (for
example, a lap top PC), and make it connect to PacketiX VPN Server or SoftEther
VPN Server for the purpose of establishing a "Remote-Access VPN Connection" .
In this case, the IP address will be assigned on the virtual network adapter
of OpenVPN automatically when the OpenVPN will connect to the Virtual HUB on
the VPN Server successfully and request an IP address and other network
parameters (e.g. DNS server address).

In other hand, if you want to build a "Site-to-Site VPN Connection" ,
use L2 (Ethernet Bridging) for OpenVPN on the computer which is set up on the
remote place for bridging. No IP-specific treatment will be done. All Ethernet
packets (MAC frames) will exchanged transparently between two or more sites.
Any computers or network equipments (e.g. routers) will be able to communicate
to other sites mutually.

VPN Server will treat a virtual VPN session from L3-mode OpenVPN as
a "VPN Client" session.
VPN Server will treat a virtual VPN session from L2-mode OpenVPN as
a "VPN Bridge" session.


3. How to Specify the Username and Password?
--------------------------------------------

The prompt of username and password will be shown when you try to use this
configuration. You have to enter the same username and password which has
already been defined on the Virtual HUB of VPN Server.

Please note that you have to create an user on the Virtual HUB in advance.

If there are two or more Virtual HUBs on the VPN Server, you have to specify
the username as:

  "Username@Virtual-HUB-Name"

or:

  "Virtual-HUB-Name\Username"

to choose which Virtual HUB to be connected. You can also choose which
Virtual HUB should be elected as a "Default HUB" when the specification of
the name of Virtual HUB will be omitted.

Please be advised that you can make OpenVPN to enter the username and password
automatically without showing a prompt. How to do it is described on the
OpenVPN manual.


* 4. About Protocol and Port Number
Both TCP and UDP are available to connect to the VPN Server by OpenVPN.

If you use TCP, the port number is same as any of the "TCP Listener Port" on
the VPN Server which is originally defined in order to accept inbound
TCP-based VPN Client session.

If you use UDP, the port number must be one of UDP ports which are defined on
the VPN Server configuration in advance. Do not confuse between TCP and UDP
since they are not concerned mutually.

You can also specify the proxy-server address if the connection should be
relayed by the proxy-server. Specify it on the configuration file.


Local testing (molecule)
------------------------

The default scenario builds the 4-platform libvirt matrix
(ubuntu2404, debian13, rocky9, alpine319 — 4096 MB each, the compile is
memory-hungry); the docker scenario covers ubuntu2404/ubuntu2604
containers with real systemd (safe cgroup-v2 recipe).

```bash
poetry install
make molecule-libvirt-converge   # iterate the converge gate (compiles ~5-15 min/platform)
make molecule-libvirt            # full test: idempotence + GOLD verify
make molecule-docker
```

The verify play executes the server: vpncmd version round-trip
(`ServerInfoGet` reports 5.02.5192), `HubList` answers with the
scenario hub, and the same query survives a service restart. A full VPN
client handshake is out of scope (needs client infra + credentials).

Copyright and license
---------------------

Code is dual licensed under the [BSD 3 clause] (https://opensource.org/licenses/BSD-3-Clause) and the [MIT License] (http://opensource.org/licenses/MIT). Choose the one that suits you best.

Reach us:

Subscribe for roles updates at [FB] (https://www.facebook.com/SoftAsap/)

Join gitter discussion channel at [Gitter](https://gitter.im/softasap)

Discover other roles at  http://www.softasap.com/roles/registry_generated.html

visit our blog at http://www.softasap.com/blog/archive.html
