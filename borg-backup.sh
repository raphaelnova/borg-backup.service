#!/bin/bash

LOG_FILE="/var/log/borg-backup.log"
FMT='--iso-8601=seconds' # `date` format

# PARTITION
DISK_PATH="/dev/disk/by-id/usb-StorageModel-0:0" # /dev/sdX
LUKS_PATH="/dev/disk/by-uuid/00000000-0000-0000-0000-000000000000" # /dev/sdX1
UUID=00000000-0000-0000-0000-000000000000
DEVICE_PATH="/dev/disk/by-uuid/${UUID}" # Decrypted FS

if [ ! -b "${DEVICE_PATH}" ]
then
    echo "[$(date $FMT)] Device UUID=${UUID} not found. Skipping backup." >> "${LOG_FILE}"
    exit 1
fi

MOUNTPOINT="$(findmnt -noTARGET ${DEVICE_PATH})"
BACKUP_PATH="${MOUNTPOINT}/borg"
TIMESTAMP=$(date +%F-%H%M%S)

{
    echo "[$(date $FMT)] Backing up data to ${BACKUP_PATH}::backup-${TIMESTAMP}..."
    borg create --stats "$BACKUP_PATH"::backup-$TIMESTAMP \
        /home /opt /etc
    echo "[$(date $FMT)] Backup completed successfully."

    # Prune old backups
    # (keep last 7 daily, last 4 weekly, last 6 monthly)
    borg prune -v --list "$BACKUP_PATH" \
        --keep-daily=7 \
        --keep-weekly=4 \
        --keep-monthly=6

    echo "[$(date $FMT)] Pruning completed."

} >> "${LOG_FILE}" 2>&1 || {

    echo "[$(date $FMT)] Backup FAILED!" >> "${LOG_FILE}"
    exit 1
}

echo "[$(date $FMT)] Removing drive..."

sync || { echo "[$(date $FMT)] Sync failed. Exiting." >> "${LOG_FILE}"; exit 1; }
udisksctl unmount -b $DEVICE_PATH \
     || { echo "[$(date $FMT)] Unmount failed. Exiting." >> "${LOG_FILE}"; exit 1; }
udisksctl lock -b $LUKS_PATH \
     || { echo "[$(date $FMT)] LUKS lock failed. Exiting." >> "${LOG_FILE}"; exit 1; }
udisksctl power-off -b $DISK_PATH \
     || { echo "[$(date $FMT)] Disk power-off failed. Exiting." >> "${LOG_FILE}"; exit 1; }

echo "[$(date $FMT)] Drive removed safely."

exit 0
