.SILENT:
.ONESHELL:
SHELL := /bin/bash

SCRIPT_DEST := /usr/local/bin/borg-backup.sh
SERVICE_DEST := /etc/systemd/system/borg-backup.service
TIMER_DEST := /etc/systemd/system/borg-backup.timer
DBUS_DEST := /etc/profile.d/borg-export-dbus.sh
CONFIG_DEST := /etc/borg-backup.conf.sh

.PHONY: all check install uninstall

all: install

check:
	shellcheck *.sh

format:
	shfmt -i 2 -ci -w borg-backup.sh

install:
	if [[ $$EUID -ne 0 ]]; then
	    echo "This target must be run as root. Try: sudo $$0"
	    exit 1
	fi
	
	echo "Installing backup script..."
	
	install -v -m 750 -o root -g root borg-backup.sh "$(SCRIPT_DEST)"
	install -v -m 644 -o root -g root borg-backup.service "$(SERVICE_DEST)"
	install -v -m 644 -o root -g root borg-backup.timer "$(TIMER_DEST)"
	install -v -m 644 -o root -g root borg-export-dbus.sh "$(DBUS_DEST)"
	if [[ ! -f $(CONFIG_DEST) ]]; then
	    install -v -m 600 -o root -g root borg-backup.conf.sh "$(CONFIG_DEST)"
	else
	    echo "'$(CONFIG_DEST)' already exists, leaving as it is"
	fi
	
	echo "Reloading systemd daemon..."
	systemctl daemon-reload
	
	echo "Enabling and starting backup timer..."
	systemctl enable --now borg-backup.timer
	
	echo "Installation complete! Backup system is now active."

uninstall:
	if [[ $$EUID -ne 0 ]]; then
	    echo "This script must be run as root. Try: sudo $$0"
	    exit 1
	fi
	
	systemctl disable --now borg-backup.timer
	rm -vf $(SCRIPT_DEST) \
	       $(SERVICE_DEST) \
	       $(TIMER_DEST) \
	       $(DBUS_DEST)
	systemctl daemon-reload
	
	echo "Borg Backup systemd setup removed."
