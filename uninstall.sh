#!/bin/bash

if [[ $EUID -ne 0 ]]; then
    echo "This script must be run as root. Try: sudo $0"
    exit 1
fi

systemctl disable --now borg-backup.timer
rm -vf /usr/local/bin/borg-backup.sh \
       /etc/systemd/system/borg-backup.service \
       /etc/systemd/system/borg-backup.timer \
       /etc/profile.d/borg-export-dbus.sh
systemctl daemon-reload

echo "Borg Backup systemd setup removed."

