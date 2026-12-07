<div align="center">

# Jio AirFiber 5G WAN for OpenWrt

**Zero-Touch Dual-Stack IPv6 (Auto-VLAN / Untagged SLAAC / DHCPv6-PD) + 464XLAT (`kmod-nat46`) + UPnP Toolkit for OpenWrt**
<br>
*Built & hardware-verified on **MediaTek Filogic (`mt7986`)** and **Qualcomm IPQ (`qualcommbe/ipq95xx`, `qualcommax/*`)** routers*

[![OpenWrt](https://img.shields.io/badge/OpenWrt-25.12.x%20%7C%20Snapshot-00B5E2?style=for-the-badge&logo=openwrt&logoColor=white)](https://openwrt.org/)
[![Targets](https://img.shields.io/badge/Platforms-MediaTek%20Filogic%20%7C%20Qualcomm%20IPQ-2B3137?style=for-the-badge)](#supported-platforms)
[![Stack](https://img.shields.io/badge/Stack-IPv6%20%2B%20464XLAT%20%2B%20UPnP-10B981?style=for-the-badge)](#what-this-toolkit-automates)
[![License](https://img.shields.io/badge/License-Personal%20Non--Commercial-E11D48?style=for-the-badge)](LICENSE)
[![YouTube](https://img.shields.io/badge/YouTube-The%20DIY%20Daddy-FF0000?style=for-the-badge&logo=youtube&logoColor=white)](https://www.youtube.com/@the_diy_daddy)

---

[Supported Platforms](#supported-platforms) ·
[Features](#what-this-toolkit-automates) ·
[Benchmarks](#measured-performance) ·
[Installation Guide](#step-by-step-installation-guide) ·
[Verification](#step-6-switch-to-jio-5g-wan--verify) ·
[CLI Options](#cli-options) ·
[Troubleshooting](#troubleshooting) ·
[Technical Report](docs/TECHNICAL_ANALYSIS.md)

</div>

---

## Overview

Jio AirFiber 5G ODUs ship with two completely different WAN provisioning modes — **untagged SLAAC `/64`** on some units, and **802.1Q VLAN `1015` (or custom VLANs) with stateful DHCPv6 `IA_NA` + `IA_PD`** on others. A stock OpenWrt flash routinely runs into **NAT64 TCP stalls**, **Jio BNG `UnspecFail` rejections**, **source-specific IPv6 drops on `464-clat`**, **missing LAN IPv6**, and the **Official OpenWrt 25.12.x `odhcp6c` regression on `mt7986`**.

This repository solves every one of those issues in a **single direct SSH command** — no manual tarball extraction into `/tmp`, no broken `464xlat` MTU tuning, and automatic protection so MediaTek patches never touch Qualcomm hardware.

---

## Supported Platforms

| Platform / Target | Tested & Compatible Routers | Recommended OpenWrt Build | `odhcp6c` & UPnP Behavior |
| :--- | :--- | :--- | :--- |
| **MediaTek Filogic**<br>`mediatek/filogic` (`mt7986`) | Jio `6J01` (`JIDU6101`, `JIDU6201`, `JIDU6401`, `JIDU6601`, `JIDU6801`), `JD-AX6-01`, Filogic AX6000 | **Official 25.12.x** *(recommended)* or **SNAPSHOT** | Auto-applies the verified `mt7986` `odhcp6c` bundle (`0755`, with rollback backup) on Official 25.12.x. Automatically installs & activates **`miniupnpd-nftables`** + **`luci-app-upnp`**. |
| **Qualcomm IPQ**<br>`qualcommbe/ipq95xx`, `qualcommax/*`, `ipq*` | Jio `6J11` (`JIDU6111`, `JIDU6411`, `JIDU6611`, `JIDU6711`, `JIDU6811`, `JIDU6911`), IPQ95xx / IPQ807x / IPQ60xx / IPQ50xx | **OpenWrt SNAPSHOT** *([`sysupgrade.bin`](https://github.com/SahilB69/jidu6j11-openwrt/releases) by [SahilB69](https://github.com/SahilB69) — required packages pre-installed)* | Auto-detects Qualcomm (`qualcomm*`, `qcom`, `qca*`, `ipq*`, `ath79`, `ar71xx`) and **strictly skips** transferring `odhcp6c`, `dhcpv6.sh`, and `dhcpv6.script`. Tries to install `miniupnpd-nftables` + `luci-app-upnp` if missing, and **proceeds cleanly** if unavailable in snapshot feeds. |

> [!IMPORTANT]
> **Qualcomm Snapshot Users:** Kernel modules on OpenWrt SNAPSHOT (`kmod-nat46`) must match your exact kernel build hash. Download the pre-built `sysupgrade.bin` from [Step 1B](#step-1b-qualcomm-ipq-routers-6j11--qualcommbeipq95xx) — it already has the required packages pre-installed.

---

## What This Toolkit Automates

| Capability | What Happens Under the Hood |
| :--- | :--- |
| **Direct One-Liner Execution** | Streams and executes directly over SSH (`wget -4 -qO- ... \| sh -s -- ...`) — zero `/tmp` downloads or manual unpacking. |
| **Smart Auto-Package Installer** | Checks and installs `464xlat`, `kmod-nat46`, `ip-tiny` *(skipped if `ip-full` is present)*, `luci-proto-ipv6` *(only if LuCI is present)*, `miniupnpd-nftables`, `luci-app-upnp`, and `tcpdump-mini` via `apk`/`opkg`. |
| **Platform-Safe `odhcp6c` Guard** | Fingerprints `DISTRIB_TARGET`, `/tmp/sysinfo/board_name`, and `/proc/device-tree/compatible`. Patches `odhcp6c` **only** on Official `25.12.x` MediaTek Filogic and **never touches** Qualcomm routers (even if `--odhcp6c-fix` is passed). |
| **Auto-VLAN Discovery (`--auto`)** | Sniffs live 802.1Q tags on your WAN port (ignoring 802.1p `vlan 0` and management-only `2405:200:.../118` VLANs like `960`), probes untagged vs VLANs, and configures **untagged**, **VLAN `1015`**, **VLAN `960`**, or any custom `--vlan <ID>`. |
| **DHCPv6 `UnspecFail` & Dynamic `IA_PD` Fix** | Sets `reqaddress='force'`, deterministic MAC-based DUID-LL (`00030001<mac>`), clean `802.1Q` `mtu='1500'` (no `promisc`), `Allow-464XLAT`, and `/etc/hotplug.d/iface/98-clat-iapd` so `clat.ip6addr` dynamically tracks Jio's live `IA_PD` `/64` across reboots & rotations. |
| **Zero-Drop Split-MTU Engine** | Applies **`1280`** device MTU on `464-clat`, **`1260`** IPv4 route MTU (`advmss 1220`), and **`1220`** `fw4` forward-chain TCP MSS clamping — eliminating Jio NAT64 stalls. |
| **UPnP IGD & PCP/NAT-PMP (`fw4`)** | Installs and activates `miniupnpd-nftables` + `luci-app-upnp` bound to `external_iface='clat'`, `external_iface6='wan6'`, `internal_iface='lan'`, `secure_mode='1'`, and `ext_allow_private_ipv4='1'`. |
| **Private Dual-Stack DNS & LAN IPv6** | Sets Google (`8.8.8.8` / `2001:4860:4860::8888`) + Cloudflare (`1.1.1.1` / `2606:4700:4700::1111`) DNS across WAN, `dnsmasq`, and LAN; automatically picks `odhcpd` `server` mode for VLAN `IA_PD` or `relay` mode for untagged SLAAC. |

---

## Measured Performance

| Benchmark (Live Jio AirFiber 5G Hardware) | Stock OpenWrt / Single MTU | This Toolkit (`1280 / 1260 / 1220` + Auto `IA_PD`) |
| :--- | :---: | :---: |
| **10 MB IPv4 Download (`464-clat`)** | `19s` *(TCP stalls & drops)* | **`3s`** (`13,589` pkts · **`0` errors · `0` drops**) |
| **Untagged ODU Dual-Stack Ping** | Drops / fails on 25.12.6 | **IPv6 `45.2 ms` · IPv4 `25.1 ms` (`0%` loss)** |
| **VLAN `1015` ODU Dual-Stack Ping** | `UnspecFail` / `100%` IPv4 loss | **IPv6 `43.1 ms` · IPv4 `42.8 ms` (`0%` loss)** |
| **LAN Global IPv6 (`2409:...`)** | ULA-only (`fd...`) | **Full dual-stack (`server` for `IA_PD`, `relay` for SLAAC)** |

> [!NOTE]
> Packet captures, NAT64 MTU math, source-specific routing traces, and Qualcomm isolation details are documented in **[`docs/TECHNICAL_ANALYSIS.md`](docs/TECHNICAL_ANALYSIS.md)**.

---

## Step-by-Step Installation Guide

### Step 1: Prepare & Flash OpenWrt (Choose Your Router Hardware)

Follow **only** the section that matches your router chipset so you flash the right firmware image:

#### Step 1A: MediaTek Filogic Routers (`6J01` / `mt7986`)

1. Open the **[OpenWrt Firmware Selector](https://firmware-selector.openwrt.org/)**, search for your MediaTek router model (e.g., Jio `6J01` / `jiorouter_ax6000-jidu6j01`), and select **OpenWrt Official 25.12.x**.
2. *(Optional)* Click **Customize installed packages and/or first boot script**:
   * **Pre-bundle packages** *(optional — standard Official builds also work because Step 4 installs missing packages automatically)*:
     ```text
     luci 464xlat kmod-nat46 ip-tiny luci-proto-ipv6 miniupnpd-nftables luci-app-upnp ca-bundle
     ```
   * **First-Boot Wi-Fi Startup Script (MediaTek Routers Only):** Paste **[`scripts/uci-defaults-wifi.sh`](scripts/uci-defaults-wifi.sh)** into **Script to run on first boot (uci-defaults)** if you want 2.4 GHz & 5 GHz Wi-Fi (`OpenWrt-Jio5G` / `12345678`) enabled immediately after flashing.
3. Click **Request Build** (or download the standard Official image) and flash it to your router.

> [!NOTE]
> The first-boot startup script (`scripts/uci-defaults-wifi.sh`) is for **MediaTek routers via OpenWrt Firmware Selector only**.

#### Step 1B: Qualcomm IPQ Routers (`6J11` / `qualcommbe/ipq95xx`)

1. Download **`sysupgrade.bin`** directly from **[SahilB69/jidu6j11-openwrt (`snapshot-202x-xx-xx`)](https://github.com/SahilB69/jidu6j11-openwrt/releases)**.
2. Flash the downloaded `sysupgrade.bin` onto your Qualcomm router.
3. **All Required Packages Are Pre-Installed:** This repository's `sysupgrade.bin` already includes the required packages (`464xlat`, `kmod-nat46`, `ip-tiny`, `luci-proto-ipv6`, etc.) pre-installed — you do **not** need OpenWrt Firmware Selector or the MediaTek startup script.

> [!TIP]
> Firmware credit for the Qualcomm `JIDU6J11` `sysupgrade.bin` build goes to **[SahilB69](https://github.com/SahilB69)** ([`SahilB69/jidu6j11-openwrt`](https://github.com/SahilB69/jidu6j11-openwrt)).

<details>
<summary><strong>Package Breakdown (Reference)</strong></summary>

| Package | Purpose |
| :--- | :--- |
| `464xlat` | CLAT userspace daemon translating IPv4 traffic over Jio's IPv6-only 5G link (`64:ff9b::/96`). |
| `kmod-nat46` | Kernel stateless IPv4 ↔ IPv6 translator (`464-clat`). **Pre-installed in the Qualcomm `sysupgrade.bin` above.** |
| `ip-tiny` | Full `iproute2` binary required for `mtu 1260 advmss 1220` route options. |
| `luci-proto-ipv6` | LuCI web interface support for DHCPv6 and IPv6 WAN configuration. |
| `miniupnpd-nftables` | Native `fw4` (`nftables`) UPnP IGDv2 + NAT-PMP/PCP daemon. |
| `luci-app-upnp` | LuCI **Services → UPnP IGD & PCP** management page. |
| `tcpdump-mini` | Installed automatically on-demand when `--auto` VLAN detection runs. |

</details>

---

### Step 2: Connect Temporary Internet (`wwan`) & Plug In Jio 5G ODU

1. Open LuCI in your browser at **`http://192.168.1.1`**.
2. Go to **Network → Wireless**, click **Scan** on a radio, and join your phone hotspot or existing Wi-Fi as a **Client** (`wwan`) assigned to the **`wan`** firewall zone.
3. Plug the **Jio AirFiber 5G ODU** Ethernet cable directly into your router's **WAN** port *(required for automatic VLAN detection)*.

---

### Step 3: Find Your Paired Jio WAN MAC & Open SSH

Check the WAN MAC sticker on the bottom of your original stock Jio router *(e.g. `A1:B1:C7:D7:E0:F2`)*, then connect to OpenWrt over SSH:

```sh
ssh root@192.168.1.1
```

---

### Step 4: Run the One-Line Setup Script

Pick **one** command below and replace the MAC with your paired Jio WAN MAC *(or omit `--mac` to keep your router's factory MAC)*:

#### Option A — Recommended: 100% Automatic Detection (`--auto`)
Automatically detects **MediaTek vs Qualcomm**, installs missing packages (`464xlat`, `kmod-nat46`, `ip-tiny`, `luci-proto-ipv6`, `miniupnpd-nftables`, `luci-app-upnp`, `tcpdump-mini`), sniffs & selects **untagged vs VLAN `1015` / custom VLAN**, activates UPnP, configures DNS/MTU/firewall, and runs a live self-check:

**(Replace the MAC with your paired Jio Router MAC: Example: "XX:XX:XX:XX:XX:XX" --> "A1:B1:C7:D7:E0:F2")**

```sh
wget -4 -qO- https://raw.githubusercontent.com/the-diy-daddy/Jio-Airfiber-5G-WAN-For-OpenWrt/main/scripts/jio-airfiber-5g-wan.sh | sh -s -- --mac "XX:XX:XX:XX:XX:XX" -y
```

#### Option B — Explicit VLAN `1015` (Stateful DHCPv6 `IA_NA` + `IA_PD` + Auto `98-clat-iapd`)

```sh
wget -4 -qO- https://raw.githubusercontent.com/the-diy-daddy/Jio-Airfiber-5G-WAN-For-OpenWrt/main/scripts/jio-airfiber-5g-wan.sh | sh -s -- --vlan 1015 --mac "XX:XX:XX:XX:XX:XX" -y
```

#### Option C — Explicit Untagged `wan` (SLAAC `/64` + IPv6 Relay)

```sh
wget -4 -qO- https://raw.githubusercontent.com/the-diy-daddy/Jio-Airfiber-5G-WAN-For-OpenWrt/main/scripts/jio-airfiber-5g-wan.sh | sh -s -- --untagged --mac "XX:XX:XX:XX:XX:XX" -y
```

#### Option D — Explicit VLAN `960` or Any Custom VLAN ID

```sh
wget -4 -qO- https://raw.githubusercontent.com/the-diy-daddy/Jio-Airfiber-5G-WAN-For-OpenWrt/main/scripts/jio-airfiber-5g-wan.sh | sh -s -- --vlan 960 --mac "XX:XX:XX:XX:XX:XX" -y
```

> [!TIP]
> * Add **`--no-restart`** if you want SSH/LuCI to stay connected while you remove `wwan` and reboot manually.
> * On an offline pre-bundled Qualcomm Snapshot image, add **`--no-pkg-install`** together with **`--vlan 1015`** or **`--untagged`**.

---

### Step 5: Remove Temporary `wwan` & Reboot

1. In LuCI, go to **Network → Wireless** and **Network → Interfaces** and **disable or remove** your temporary `wwan` Wi-Fi client so IPv4 traffic routes strictly over Jio `464-clat`.
2. Reboot the router:
   ```sh
   reboot
   ```

---

### Step 6: Switch to Jio 5G WAN & Verify

Wait **1–2 minutes** after reboot for the Jio ODU handshake, reconnect via SSH, and run this verification block:

```sh
ifstatus wan6 | grep -E '"up"|"proto"|"device"|"address"|"target"'
cat /proc/net/nat46/control
ip link show dev 464-clat | grep -o 'mtu [0-9]*'
ip route show dev 464-clat
nft list chain inet fw4 clat_mss_clamp
/etc/init.d/miniupnpd status 2>/dev/null || true
ping -6 -c 2 2606:4700:4700::1111
ping -4 -c 2 1.1.1.1
wget -4 -qO- -T 5 https://api.ipify.org && echo ""
```

#### Expected Healthy Output
```text
"up": true,
"proto": "dhcpv6",
"device": "wan.1015",   # or "wan" on untagged ODUs
"address": "2409:xxxx:xxxx:xxxx::xxxx",
local.v6 2409:xxxx:xxxx:xxxx::464/128 ... remote.v6 64:ff9b::/96
mtu 1280
default scope link metric 2048 mtu 1260 advmss 1220
... maxseg size set 1220
running
2 packets transmitted, 2 packets received, 0% packet loss
2 packets transmitted, 2 packets received, 0% packet loss
49.36.xxx.xxx
```

You can also view active UPnP port mappings in LuCI under **Services → UPnP IGD & PCP** (when `luci-app-upnp` is installed).

---

## CLI Options

<details>
<summary><strong>Full <code>jio-airfiber-5g-wan.sh</code> CLI Reference, Logs & Rollback</strong> (click to expand)</summary>

| Flag | Description |
| :--- | :--- |
| `--auto` | Auto-detect untagged vs VLAN ID on live WAN port *(default when `-y` is passed without a mode)*. |
| `--untagged` | Force untagged WAN mode (SLAAC `/64` + IPv6 relay). |
| `--vlan <ID>` | Force any 802.1Q VLAN ID (`1`–`4094`), e.g. `--vlan 1015` or `--vlan 960`. |
| `--vlan1015` / `--vlan960` | Shorthands for `--vlan 1015` and `--vlan 960`. |
| `--wan-dev <DEV>` | Override physical WAN port name *(auto-detected, default `wan`; useful if a board uses `eth1`/`wan0`)*. |
| `--mac "<MAC>"` | Clone a paired WAN MAC address *(auto-generates DUID-LL `00030001<mac>` in VLAN mode)*. |
| `--clientid "<HEX>"` | Override the DHCPv6 Client-ID / DUID manually. |
| `--ipv6-mode <mode>` | `auto` *(default: `relay` for untagged, `server` for VLAN `IA_PD`)*, `relay`, or `server`. |
| `--nat64-prefix "<CIDR>"` | Override Jio NAT64 IPv6 prefix *(default: `64:ff9b::/96`)*. |
| `--upnp` / `--no-upnp` | Install & activate *(default)* or skip `miniupnpd-nftables` + `luci-app-upnp`. |
| `--led` / `--no-led` | Enable *(default)* or skip installing the `jio-wan-led` status daemon. |
| `--odhcp6c-fix` / `--no-odhcp6c-fix` | Force or skip the Official `25.12.x` `mt7986` `odhcp6c` patch *(auto-applied only on Official `25.12.x` MediaTek Filogic; **always skipped on Qualcomm**)*. |
| `--no-pkg-install` | Skip automatic `apk`/`opkg` package installation *(for offline pre-bundled images)*. |
| `--no-restart` | Write & commit everything to flash without triggering `network restart`. |
| `-y`, `--yes` | Non-interactive mode — accept defaults for any omitted options. |

#### Inspect Setup & Post-Restart Logs
```sh
cat /tmp/jio-5g-setup.log
cat /tmp/jio-network-restart.log
```

#### Standalone MediaTek `mt7986` `odhcp6c` Rollback
```sh
wget -4 -qO- https://raw.githubusercontent.com/the-diy-daddy/Jio-Airfiber-5G-WAN-For-OpenWrt/main/scripts/apply-mt7986-odhcp6c.sh | sh -s -- --rollback
```

</details>

---

## Troubleshooting

<details>
<summary><strong>Common Issues & Instant Fixes</strong> (click to expand)</summary>

| Symptom | Cause & Fix |
| :--- | :--- |
| **Qualcomm Snapshot missing `kmod-nat46`** | Snapshot kernel modules must match the exact kernel build hash. Flash the pre-built `sysupgrade.bin` from [SahilB69/jidu6j11-openwrt (`snapshot-202x-xx-xx`)](https://github.com/SahilB69/jidu6j11-openwrt/releases), which has the required packages pre-installed. |
| **Qualcomm Snapshot couldn't install UPnP packages** | Expected if snapshot feeds drifted or the router is offline. The script logs a warning and finishes WAN/464XLAT setup normally; pre-bundle `miniupnpd-nftables luci-app-upnp` in your next snapshot image to activate UPnP. |
| **VLAN `1015` shows `"up": true` + DNS `2405:200:800::3`, no `2409:` IP** | Pass your paired Jio router's exact WAN MAC via `--mac` (generates `clientid='00030001<mac>'` and `reqaddress='force'`), and power-cycle the Jio ODU for 60 seconds after unplugging the stock router. |
| **IPv6 works on VLAN `1015`, but `ping -4 1.1.1.1` has 100% loss** | Check `cat /proc/net/nat46/control` and verify `local.v6` ends in `::464/128` inside your `IA_PD` prefix. Trigger a sync manually with `INTERFACE=wan6 ACTION=ifup /etc/hotplug.d/iface/98-clat-iapd`. |
| **VLAN `960` detected during packet capture** | On most Jio ODUs, VLAN `960` is Jio's internal management/ACS VLAN (`2405:200:.../118`), not public internet. `--auto` skips it automatically. |
| **IPv4 still routing via temporary phone hotspot** | Disable or delete `wwan` in LuCI so `ip -4 route` lists only `464-clat` as the default route. |

</details>

---

## Repository Structure

```text
Jio-Airfiber-5G-WAN-For-OpenWrt/
├── README.md                           # Step-by-step setup guide (MediaTek & Qualcomm)
├── LICENSE                             # Personal, non-commercial license & video terms
├── CREDITS.md                          # Acknowledgments & contributors
├── .gitattributes                      # Enforces Unix LF scripts & binary odhcp6c
├── docs/
│   └── TECHNICAL_ANALYSIS.md           # Packet-level root cause analysis, benchmarks & Qualcomm isolation
├── files/
│   ├── odhcp6c                         # Verified mt7986 (MediaTek Filogic 25.12.x) ELF binary — never installed on Qualcomm
│   ├── dhcpv6.sh                       # netifd dhcpv6 protocol handler (MediaTek Official 25.12.x only)
│   └── dhcpv6.script                   # odhcp6c state hook script (MediaTek Official 25.12.x only)
└── scripts/
    ├── jio-airfiber-5g-wan.sh          # Universal zero-touch installer (MediaTek + Qualcomm, Auto-VLAN, IA_PD, UPnP)
    ├── apply-mt7986-odhcp6c.sh         # Standalone MediaTek 25.12.x odhcp6c fix & rollback (blocks Qualcomm)
    ├── jio-wan-led.sh                  # Standalone WAN/464XLAT LED status monitor
    └── uci-defaults-wifi.sh            # First-boot Wi-Fi startup script (MediaTek Firmware Selector only)
```

---

## Credits & License

* **Author & Maintainer:** **The DIY Daddy** ([GitHub](https://github.com/the-diy-daddy) · [YouTube `@the_diy_daddy`](https://www.youtube.com/@the_diy_daddy))
* **Contributors & Acknowledgments:** Full credits to **[SahilB69](https://github.com/SahilB69)** (Qualcomm `jidu6j11-openwrt` `sysupgrade.bin` firmware), **[marufagul](https://github.com/marufagul)**, and **Google Gemini** in **[CREDITS.md](CREDITS.md)**.

> [!WARNING]
> **Copyright © 2026 The DIY Daddy.** Strictly for **personal, non-commercial use**. Creating, publishing, or monetizing video content based on this repository is prohibited without prior written permission — see **[LICENSE](LICENSE)** for full terms.
