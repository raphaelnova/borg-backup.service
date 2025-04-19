#!/bin/bash

LOG_FILE="/var/log/borg-backup.log"

# PARTITION
UUID=00000000-0000-0000-0000-000000000000
DEVICE_PATH="/dev/disk/by-uuid/${UUID}"

if [ ! -b "${DEVICE_PATH}" ]
then
    echo "[$(date --iso-8601=seconds)] Device UUID=${UUID} not found. Skipping backup." >> "${LOG_FILE}"
    exit 1
fi

MOUNTPOINT="$(findmnt -noTARGET ${DEVICE_PATH})"
BACKUP_PATH="${MOUNTPOINT}/borg"
TIMESTAMP=$(date +%F-%H%M%S)

{
    echo "[$(date --iso-8601=seconds)] Backing up data to ${BACKUP_PATH}::backup-${TIMESTAMP}..."
    borg create --stats "$BACKUP_PATH"::backup-$TIMESTAMP \
        /home /opt /etc
    echo "[$(date --iso-8601=seconds)] Backup completed successfully."

    # Prune old backups
    # (keep last 7 daily, last 4 weekly, last 6 monthly)
    borg prune -v --list "$BACKUP_PATH" \
        --keep-daily=7 --keep-weekly=4 --keep-monthly=6
    echo "[$(date --iso-8601=seconds)] Pruning completed."

} >> "${LOG_FILE}" 2>&1 || {

    echo "[$(date --iso-8601=seconds)] Backup FAILED!" >> "${LOG_FILE}"
}

exit 0
