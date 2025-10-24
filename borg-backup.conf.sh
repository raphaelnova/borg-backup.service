# shellcheck shell=bash
# shellcheck disable=SC2034

CFG_ADMIN_USER=username
CFG_LOG_FILE=/var/log/borg-backup.log
CFG_BACKUP_TARGETS=(
   /home
   /opt
   /etc
)
CFG_EXCLUDE_TARGETS=(
  /home/*/.cache
  /home/*/.local/share
  /home/*/.local/state
  **/.venv
  **/venv
  **/node_modules
)
# /dev/disk/by-id/${CFG_DISK_ID} --> /dev/sdX
CFG_DISK_ID="usb-StorageModel-IDS-0:0"
# /dev/disk/by-uuid/${CFG_LUKS_UUID} --> /dev/sdX1
CFG_LUKS_UUID=00000000-0000-0000-000-000000000000
# /dev/disk/by-uuid/${CFG_DEVICE_UUID} --> /dev/sdX2
CFG_DEVICE_UUID=00000000-0000-0000-000-000000000000
CFG_BACKUP_PATH=/borg

