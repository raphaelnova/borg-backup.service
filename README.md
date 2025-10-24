# Borg backup service
A Systemd service that runs `borg` periodically.

## Script usage
```
Usage: borg-backup.sh [OPTIONS]

Options:
  -d, --dry-run          Simulate execution without making any changes
  -l, --log-file=FILE    Log file (default: read from config)

Examples:
  ./borg-backup.sh
  ./borg-backup.sh --dry-run
  ./borg-backup.sh --dry-run --log-file=test.log
```

## TODO
- Use associative arrays to eliminate global vars
- Parameterize the config file (egg-and-chicken problem with `read_options`)
- Check if the mountpoint is being used before ejecting (e.g. open editor)
- Work with non-encrypted devices (don't assume LUKS)

