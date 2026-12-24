#!/data/data/com.termux/files/usr/bin/bash

termux-wake-lock
pgrep -f runsvdir >/dev/null || runsvdir -P $PREFIX/var/service >/dev/null 2>&1 &
