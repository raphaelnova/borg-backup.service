#!/bin/bash

set -o errexit -o nounset -o pipefail

DRY_RUN="false"

TMP_LOG_FILE=$(mktemp /tmp/borg-backup-log.XXXXX)
log() {
  echo "[$(date +%FT%T)]" "$@"
}

load_config() {
  local config_file="$1"

  if [[ ! -f "$config_file" ]]; then
    log "Config file not found: $config_file"
    exit 1
  fi

  log "Reading config from $config_file"
  # Shellcheck can't check path determined at runtime
  # shellcheck source=/dev/null
  source "$config_file"
}

# Called from a trap, Shellcheck can't detect it
# shellcheck disable=SC2329
notify_user() {
  local username="$1"
  local title="$2"
  local message="$3"
  local env_file

  if ! id "$username" >/dev/null 2>&1; then
    log "Can't notify '$username' because user does not exist."
    exit
  fi

  env_file="/run/user/$(id -u "$username")/session_env"

  if [[ -f "$env_file" ]]; then
    set -o allexport
    # Shellcheck can't check path determined at runtime
    # shellcheck source=/dev/null
    source "$env_file"
    set +o allexport
    sudo -u "$username" \
      DISPLAY="$DISPLAY" \
      DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" \
      notify-send -u critical --icon=error "$title" "$message"
  fi
}

# Called from a trap, Shellcheck can't detect it
# shellcheck disable=SC2329
err_report() {
  echo -n "ERROR: Borg backup script failed. " >&3
  echo "Check '${LOG_FILE:-journalctl}' for details." >&3

  if [[ -f "${TMP_LOG_FILE:-}" ]]; then
    if [[ -f "${LOG_FILE:-}" ]]; then
      cat "$TMP_LOG_FILE" >>"${LOG_FILE}"
    else
      cat "$TMP_LOG_FILE" >&3
    fi
    rm "$TMP_LOG_FILE"
  fi

  notify_user \
    "${CFG_ADMIN_USER:-}" \
    "Borg Backup" \
    "Backup failed! Check the logs for more details."
}
trap '[[ "$?" == 0 ]] || err_report' ERR EXIT INT TERM

read_options() {
  local tmp_getopt_err
  local options

  tmp_getopt_err="$(mktemp /tmp/borg-getopt.err.XXXXX)"
  options="$(
    getopt -n "$0" \
      -o dl: \
      -l dry-run,log-file: \
      -- "$@" \
      2>"$tmp_getopt_err"
  )"

  if [[ $? != 0 || -s $tmp_getopt_err ]]; then
    echo "Failed to read options: $*"
    cat "$tmp_getopt_err"
    rm "$tmp_getopt_err"
    exit 1
  fi
  rm "$tmp_getopt_err"

  eval set -- "$options"

  while true; do
    case "$1" in
      -d | --dry-run)
        log "Dry-run mode enabled: No changes will be made."
        DRY_RUN="true"
        cmd() { log "\$ $*"; }
        shift
        ;;

      -l | --log-file)
        LOG_FILE="$(realpath "$2")"
        shift 2
        ;;

      --)
        shift
        break
        ;;

      *)
        log "Invalid option: $1"
        exit 1
        ;;
    esac
  done
}

backup() {
  log "Starting Borg backup script."

  local device_path
  local backup_path
  local archive

  device_path="/dev/disk/by-uuid/${CFG_DEVICE_UUID}" # Decrypted FS
  if [[ "$DRY_RUN" == "false" ]]; then
    if [[ ! -b "${device_path}" ]]; then
      log "Device UUID=${CFG_DEVICE_UUID} not found. Skipping backup."
      exit 1
    else
      backup_path="$(findmnt -noTARGET "${device_path}")${CFG_BACKUP_PATH}"
    fi
  else
    backup_path="/mnt/dry_run_device${CFG_BACKUP_PATH}"
  fi

  archive="${backup_path}::backup-$(date +%F-%H%M%S)"

  log "Backing up data to $archive..."
  cmd borg create \
      --stats \
      --exclude-caches \
      --exclude "${CFG_EXCLUDE_TARGETS[@]}" \
      "$archive" \
      "${CFG_BACKUP_TARGETS[@]}" \
    || [[ $? -eq 1 ]] # borg returns 1 on warnings and errexit doesn't like it
  log "Backup completed successfully."

  # Prune old backups
  # (keep last 7 daily, last 4 weekly, last 6 monthly)
  cmd borg prune -v --list "$backup_path" \
    --keep-daily=7 \
    --keep-weekly=4 \
    --keep-monthly=6

  log "Pruning completed. Removing drive..."

  cmd sync || {
    log "Disk sync failed. Exiting."
    exit 1
  }
  cmd udisksctl unmount -b "$device_path" ||
    {
      log "Partition unmount failed. Exiting."
      exit 1
    }
  cmd udisksctl lock -b "/dev/disk/by-uuid/$CFG_LUKS_UUID" ||
    {
      log "LUKS lock failed. Exiting."
      exit 1
    }
  cmd udisksctl power-off -b "/dev/disk/by-id/$CFG_DISK_ID" ||
    {
      log "Disk power-off failed. Exiting."
      exit 1
    }

  log "Drive removed safely."

  exit 0
}

run_script() {
  exec 3>&1 1>>"$TMP_LOG_FILE" 2>&1

  load_config "/etc/borg-backup.conf.sh"

  # Default options (no dry-run, config log-file):
  cmd() { "$@"; }
  LOG_FILE="$CFG_LOG_FILE"

  read_options "$@"

  exec 1>>"$LOG_FILE" 2>&1
  cat "$TMP_LOG_FILE"
  rm "$TMP_LOG_FILE"
  unset TMP_LOG_FILE

  backup
}

run_script "$@"
