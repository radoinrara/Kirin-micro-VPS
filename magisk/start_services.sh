#!/system/bin/sh

while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 2
done

# Wait 15 seconds for Wi-Fi to connect
sleep 15

# 1. Launch Termux silently in the background (starts runsvdir: sshd, beszel-hub, beszel-agent)
am startservice --user 0 \
  -n com.termux/com.termux.app.RunCommandService \
  -a com.termux.RUN_COMMAND \
  --es com.termux.RUN_COMMAND_PATH "/data/data/com.termux/files/home/.termux/boot_start.sh" \
  --ez com.termux.RUN_COMMAND_BACKGROUND true

# 2. Wait 2 minutes (120s) safety window, then switch to headless VPS mode
(
  sleep 120
  sh /data/adb/headless.sh
) &
