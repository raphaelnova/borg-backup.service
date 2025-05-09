#!/bin/bash

set -o errtrace -o errexit -o nounset -o pipefail

TARGETS=(
   /home
   /opt
   /etc
)
# PARTITION
DISK_PATH="/dev/disk/by-id/usb-StorageModel-0:0" # /dev/sdX
LUKS_PART_PATH="/dev/disk/by-uuid/00000000-0000-0000-0000-000000000000" # /dev/sdX1
DEVICE_UUID=00000000-0000-0000-0000-000000000000
DEVICE_PATH="/dev/disk/by-uuid/${DEVICE_UUID}" # Decrypted FS

LOG_FILE="/var/log/borg-backup.log"
if [[ "${1-}" == "--dry-run" ]]
then
    run () { echo "\$ $*"; }
    LOG_FILE="${2-/tmp/borg-backup-test.log}"
    echo "Dry-run mode enabled: No changes will be made."
else
    run () { "$@"; }
fi

# This function is called from a trap, Shellcheck can't detect it
# shellcheck disable=SC2329
notify_user () {
    USERNAME="$1"
    TITLE="$2"
    MESSAGE="$3"

    ENV_FILE="/run/user/$(id -u "$USERNAME")/session_env"

    if [ -f "$ENV_FILE" ]; then
        set -o allexport
        # Shellcheck can't check path determined at runtime
        # shellcheck source=/dev/null
        source "$ENV_FILE"
        set +o allexport
        sudo -u "$USERNAME" DISPLAY="$DISPLAY" DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" \
            notify-send -u critical --icon=error "$TITLE" "$MESSAGE"
    fi
}

exec 3>&1 1>>"$LOG_FILE" 2>&1

# This function is called from a trap, Shellcheck can't detect it
# shellcheck disable=SC2329
err_report () {
    echo "ERROR: Borg backup script failed, check $LOG_FILE for details." >&3
    notify_user raphael "Borg Backup" "Backup failed! Check the logs for more details."
}
trap '[ "$?" -eq 0 ] || err_report' ERR EXIT INT TERM

log () {
    echo "[$(date +%FT%T)]" "$@"
}

log "Starting Borg backup script."
>>>>>>> 9b49d1f (Refactoring with strict mode, better logging and dry-run mode.)

if [ ! -b "${DEVICE_PATH}" ]
then
    log "Device UUID=${DEVICE_UUID} not found. Skipping backup."
    exit 1
fi

BACKUP_PATH="$(findmnt -noTARGET ${DEVICE_PATH})/borg"
ARCHIVE="${BACKUP_PATH}::backup-$(date +%F-%H%M%S)"

log "Backing up data to $ARCHIVE..."
run borg create --stats "$ARCHIVE" "${TARGETS[@]}"
log "Backup completed successfully."

# Prune old backups
# (keep last 7 daily, last 4 weekly, last 6 monthly)
run borg prune -v --list "$BACKUP_PATH" \
    --keep-daily=7 \
    --keep-weekly=4 \
    --keep-monthly=6

log "Pruning completed. Removing drive..."

run sync || { log "Sync failed. Exiting."; exit 1; }
run udisksctl unmount -b $DEVICE_PATH \
     || { log "Unmount failed. Exiting."; exit 1; }
run udisksctl lock -b $LUKS_PART_PATH \
     || { log "LUKS lock failed. Exiting."; exit 1; }
run udisksctl power-off -b $DISK_PATH \
     || { log "Disk power-off failed. Exiting."; exit 1; }

log "Drive removed safely."

exit 0
