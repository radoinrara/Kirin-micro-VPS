#!/system/bin/sh

# 1. Keep CPU & Wi-Fi awake for SSH and Beszel
echo "vps_lock" > /sys/power/wake_lock

# 2. Stop Android UI (both zygote and zygote64 cleanly)
stop
stop surfaceflinger

# 3. Stop standard & vendor media, camera, and cellular daemons
stop audioserver
stop cameraserver
stop CameraDaemon
stop media
stop mediaextractor
stop media.swcodec
stop vendor.media.omx
stop vendor.ril-daemon

# 4. Stop GPS / Location daemons
stop agnsscontrol
stop hal_gnss_service_1-2
stop hisupl_service
stop hsgnss
stop supl20clientd

# 5. Stop Bluetooth, NFC & Fingerprint HALs
stop vendor.bluetooth-1-0
stop nfc_hal_ext_service
stop fps_hal_ext

# 6. Stop DRM & remaining Audio/Media HALs
stop drm
stop vendor.drm-clearkey-hal-1-1
stop vendor.drm-hal-1-0
stop vendor.drm-widevine-hal-1-1
stop vendor.cas-hal-1-0
stop mediacomm@2.0-service
stop mediametrics
stop vendor.audio-hal-2-0

# 7. Stop Android telemetry, tracing & incident daemons
stop traced
stop traced_probes
stop statsd
stop incidentd

# 8. Stop Sensors, Motion, Vibrator & Light HALs
stop activityrecognition_1_1
stop motion-hal-1-0
stop sensors-hal-1-0_hw
stop vibrator-HW-1-0
stop light-ext-hal-2-0

# 9. Stop Huawei analytics & app install daemons
stop hwhiview-hal-1-0
stop dubai-hal-1-1
stop installd
stop mdnsd

# 10. Stop remaining GPS watchdog, touchscreen HAL & secure element HAL
stop watchlssd
stop tp-hal-1-0
stop secure_element_hal_service

# 11. Turn off screen backlight
echo 0 > /sys/class/leds/lcd_backlight0/brightness

# 12. Hybrid Swap: 2 GB ZRAM (Priority 100) + 4 GB Disk Swap (Priority 10)
/system/bin/swapoff /dev/block/zram0 2>/dev/null
/system/bin/swapoff /data/swapfile 2>/dev/null
echo 1 > /sys/block/zram0/reset
echo lz4 > /sys/block/zram0/comp_algorithm 2>/dev/null
echo 2147483648 > /sys/block/zram0/disksize
/system/bin/mkswap /dev/block/zram0 >/dev/null 2>&1
/system/bin/swapon -p 100 /dev/block/zram0
[ -f /data/swapfile ] && /system/bin/swapon -p 10 /data/swapfile
echo 60 > /proc/sys/vm/swappiness

# 13. Wait 10 seconds, then flush and drop disk caches
sleep 10
sync
echo 3 > /proc/sys/vm/drop_caches

# 14. 24/7 Battery Bypass Loop (kills any old loop first so it never duplicates)
[ -f /data/local/tmp/bat_loop.pid ] && kill "$(cat /data/local/tmp/bat_loop.pid)" 2>/dev/null
(
  CAP_FILE="/sys/class/power_supply/Battery/capacity"
  CHG_CTRL="/sys/class/hw_power/charger/charge_data/enable_charger"

  while true; do
    CAP=$(cat "$CAP_FILE" 2>/dev/null)
    if [ -n "$CAP" ]; then
      if [ "$CAP" -ge 60 ]; then
        echo 0 > "$CHG_CTRL"
      elif [ "$CAP" -le 55 ]; then
        echo 1 > "$CHG_CTRL"
      fi
    fi
    sleep 60
  done
) &
echo $! > /data/local/tmp/bat_loop.pid
