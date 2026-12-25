# 📱 kirin-micro-VPS

Turn a rooted **Huawei P30 Lite (Kirin 710)** into a ultra-lean, 24/7 headless Linux micro-VPS using **LineageOS**, **Magisk**, **Termux**, **`runit` (`termux-services`)**, and **Beszel** monitoring.

### ✨ Features
- **Zero-Touch Silent Boot:** Automatically launches Termux silently in the background (`0 sessions`) on startup and supervises SSH + Beszel via `runsvdir`.
- **Aggressive Headless RAM Optimization (~540 MB Used):** Stops Android UI (`zygote`, `surfaceflinger`) and non-essential HALs after a 2-minute safety window, freeing **~3.17 GB of physical RAM** while keeping Kirin 710's hardware watchdogs stable.
- **24/7 Hardware Wall-Bypass Battery Protection:** Uses Huawei's kernel charger switch (`enable_charger`) to charge up to **60%**, then switches to **0 mA wall-powered bypass** (recharging only if it drops to **55%**).
- **Hybrid Priority Swap (~6 GB Total):** Combines **2 GB `lz4` ZRAM (Priority 100)** for zero-wear RAM compression with a **4 GB disk swapfile (Priority 10)** for heavy workloads.
- **Custom CLI Power Monitor (`bat`):** Instant terminal readout of battery level, bypass status, current (`mA`), temperature (`°C`), voltage, and USB input.
- **Lightweight Web Monitoring:** Built-in `runit` templates for **Beszel Hub** and **Beszel Agent**.

---

### 🛠 Prerequisites (Base Device Setup)
This guide assumes you have already completed the base device preparation (plenty of guides are available online for each step):
1. **Device:** Huawei P30 Lite (`Kirin 710`), downgraded from EMUI 12 to EMUI 9.x so custom partitions can be flashed.
2. **Custom ROM & Recovery:** **TWRP Recovery 3.2.1-0** and **LineageOS** installed, with all unnecessary Android/Google bloatware removed.
3. **Root:** **Magisk** installed and working.
4. **Termux:** Installed from F-Droid/GitHub releases, updated (`pkg update && pkg upgrade`), and granted permanent **Superuser** permission in Magisk.

> **⚠️ Hardware Note:** The sysfs paths for the screen backlight (`/sys/class/leds/lcd_backlight0/brightness`) and hardware charger bypass (`/sys/class/hw_power/charger/charge_data/enable_charger`) are tested specifically on the **Huawei P30 Lite (Kirin 710)**. Other devices may use different kernel paths.

---

### 🚀 Installation Guide

#### Step 1: Install Required Termux Packages & Enable External Commands
Inside Termux, install OpenSSH and `termux-services`, and allow Magisk to trigger Termux silently at boot:

```bash
pkg update && pkg upgrade -y
pkg install openssh termux-services -y

mkdir -p ~/.termux
echo "allow-external-apps = true" >> ~/.termux/termux.properties
termux-reload-settings
```

#### Step 2: Configure Hardened SSH (Key-Only, Custom Port)
1. Copy your PC's public SSH key (`id_ed25519.pub`) into `~/.ssh/authorized_keys` (`chmod 600 ~/.ssh/authorized_keys`).
2. Copy `termux/sshd_config.example` to `$PREFIX/etc/ssh/sshd_config` (uses **Port 8022** and disables password logins).

#### Step 3: Set Up `runit` Services (`sshd` + Beszel)
1. Download the `linux_arm64` binaries for **Beszel** (`beszel` and `beszel-agent`) into `~/beszel/`.
2. Create the `runit` service directories and copy the scripts from `beszel/`:
   ```bash
   mkdir -p \$PREFIX/var/service/sshd PREFIX/var/service/beszel-hub PREFIX/var/service/beszel-agent
   # Copy sshd.run -> \$PREFIX/var/service/sshd/run
   # Copy beszel-hub.run -> \$PREFIX/var/service/beszel-hub/run
   # Copy beszel-agent.run.example -> \$PREFIX/var/service/beszel-agent/run (fill in your KEY and TOKEN)
   chmod +x \$PREFIX/var/service/*/run
   ```

#### Step 4: Install Termux Boot Script & `bat` CLI Tool
```bash
cp termux/boot_start.sh ~/.termux/boot_start.sh
chmod +x ~/.termux/boot_start.sh

cp termux/bat \$PREFIX/bin/bat
chmod +x \$PREFIX/bin/bat
```

#### Step 5: Create the 4 GB Overflow Swapfile
```bash
su -c '
dd if=/dev/zero of=/data/swapfile bs=1M count=4096
chmod 600 /data/swapfile
mkswap /data/swapfile
'
```

#### Step 6: Install Magisk Boot & Headless Scripts
> **Note:** Check your Termux app UID (`id -u`) before deploying. This repo uses `u0_a168` (`10168`).

```bash
su -c '
cp magisk/headless.sh /data/adb/headless.sh
chown root:root /data/adb/headless.sh
chmod 700 /data/adb/headless.sh

cp magisk/start_services.sh /data/adb/service.d/start_services.sh
chown root:root /data/adb/service.d/start_services.sh
chmod 755 /data/adb/service.d/start_services.sh
'
```

#### Step 7: Reboot & Verify
Reboot your phone (`su -c "reboot"`):
- **At ~20 seconds:** Termux starts silently in the background (`0 sessions`) and brings up **SSH (port 8022)** and **Beszel (port 8090)**.
- **At ~2 minutes 15 seconds:** `/data/adb/headless.sh` runs automatically, shuts off the screen backlight, drops RAM usage to **~540 MB**, enables **2 GB ZRAM + 4 GB Swap**, and activates **55%–60% battery bypass**.

---

### 📊 Quick Commands
- **Check Battery & Power Bypass:** `bat`
- **Check RAM & Hybrid Swap:** `free -m`
- **Check Supervised Services:** `sv status $PREFIX/var/service/*`

---

### ⚠️ Important Caveats & Known Issues

1. **Termux DNS Stops Working in Headless Mode (Install Ubuntu `chroot` First!):**
   - When `headless.sh` runs `stop`, Android shuts down `system_server`, which clears `netd` DNS resolution for native Termux apps (`bionic` libc). As a result, `pkg install`, `curl` by hostname, and `git` inside Termux will fail to resolve domains while headless mode is active.
   - **Recommended Workaround:** Set up your **Ubuntu ARM64 `chroot`** (e.g., in `/data/local/ubuntu` with `nameserver 1.1.1.1` in `/etc/resolv.conf`) and install your main Termux packages **before** enabling `start_services.sh`. Programs inside Ubuntu `chroot` use standard Linux `glibc` and resolve DNS directly via `/etc/resolv.conf` 24/7, even when Android is completely stopped.
   - For standalone daemons in Termux (like **Shadowsocks**), configure an explicit DNS server inside the app config (e.g., `"dns": "1.1.1.1"`).

2. **Wi-Fi Auto-Reconnect After Modem Reboot:**
   - Because `system_server` is stopped in headless mode, the phone will not automatically reconnect to Wi-Fi if your router/modem reboots or drops the connection.
   - A lightweight `wpa_cli` watchdog solution is planned and **coming soon**. If you have tested a clean auto-reconnect script for Kirin/Hisilicon `wpa_supplicant` in headless mode, **contributions and Pull Requests are very welcome!**

---

### 🎯 What Next? Install Anything You Want!
With **~3.17 GB of free RAM**, **6 GB of hybrid ZRAM/swap**, and **24/7 battery bypass** running smoothly, your phone is now a true Linux micro-VPS ready for whatever you want to self-host:
- **Linux `chroot` / `proot-distro` Environments:** Run full **Ubuntu** or **Debian** ARM64 containers for standard Linux packages and services.
- **Web Servers & Full-Stack Apps:** Host **Nginx / Apache**, **Node.js**, **Python**, **PHP + MariaDB**, or full business platforms like **ERPNext**.
- **Databases & Caching:** Run **PostgreSQL**, **MariaDB**, **SQLite**, or **Redis**.
- **Automation & Bots:** Keep **Telegram / Discord bots**, **n8n**, or **cron** background workers online 24/7.
- **Private Cloud & Media:** Self-host **FileBrowser**, **Syncthing**, or lightweight **Git** servers.

---

### 💬 Feedback & Contributions
Have questions, improvements, or tested these scripts on another Huawei/Kirin device? **Feel free to open an Issue, leave a comment, or submit a Pull Request!**
