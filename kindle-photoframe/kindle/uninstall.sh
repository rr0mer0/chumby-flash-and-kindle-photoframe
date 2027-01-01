#!/bin/sh
# Cleanly uninstall Kindle Wireless Dock Photo Frame

stop photoframe 2>/dev/null
pkill -f "/var/local/photoframe/daemon.sh" 2>/dev/null
pkill -f "/var/local/photoframe/session.sh" 2>/dev/null
pkill -f "L:D_N:dialog_ID:photoframe_M:true_PC:N_O:U" 2>/dev/null
lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
echo 1 > /sys/class/power_supply/bd71827_bat/charging 2>/dev/null || true

mntroot rw
rm -f /etc/upstart/photoframe.conf
mntroot ro

rm -rf /var/local/photoframe /mnt/us/documents/photoframe.sh /mnt/us/documents/photoframe.sh.sdr
echo "Photo frame daemon and library launcher uninstalled. You can also delete /mnt/us/photoframe over USB if desired."
