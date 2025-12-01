# Borg System Backup & Restore Documentation

## Overview
This project provides a Time Machine-like backup system for Linux machines using BorgBackup, cron, and SSH keys. It enables full system and individual file restoration, with deduplication, compression, and desktop notifications.

## Setup Steps
### Prerequisites
- Ubuntu or Debian-based Linux
- Packages: `borgbackup`, `cron`, `libnotify-bin`, `mailutils` (optional for email)

### SSH Key Setup (as root)
1. Generate SSH key:
   ```bash
   sudo ssh-keygen
   # Press Enter for defaults, leave passphrase blank
   ```
2. Copy key to backup server (replace `morse` and username as needed):
   ```bash
   sudo ssh-copy-id lea@morse
   ```
3. Test passwordless SSH:
   ```bash
   sudo ssh lea@morse
   ```

### Borg Repository Initialization (per machine)
1. On each machine, initialize its own repo on the server (using the computer's hostname):
   ```bash
   HOSTNAME=$(hostname)
   borg init --encryption=repokey-blake2 lea@morse:/home/lea/borg-backups/$HOSTNAME
   ```
2. Export and store the key safely:
   ```bash
   mkdir -p ~/keys
   borg key export lea@morse:/home/lea/borg-backups/$(hostname) ~/keys/encrypted-key-backup-$(hostname)
   ```

borg create --progress --stats $REPO::"$(date +%Y-%m-%dT%H:%M:%S)" / $EXCLUDES >> "$LOGFILE" 2>&1
## Backup Script
Script: `/home/lea/Scripts/backup_borg.sh`
```bash
#!/bin/bash
HOSTNAME=$(hostname)
LOGFILE="/var/log/borg-backup.log"
REPO="lea@morse:/home/lea/borg-backups/$HOSTNAME"
EXCLUDES="--exclude /proc --exclude /tmp --exclude /dev --exclude /sys --exclude /run --exclude /mnt --exclude /media --exclude /lost+found"

borg create --progress --stats $REPO::"$(date +%Y-%m-%dT%H:%M:%S)" / $EXCLUDES >> "$LOGFILE" 2>&1

# Desktop notification with last summary (works when run as root)
SUMMARY=$(awk '/^Repository:/, /^-+$/' "$LOGFILE" | tail -n 30)
if command -v notify-send >/dev/null; then
   export DISPLAY=:0
   export XAUTHORITY=/home/lea/.Xauthority
   sudo -u lea DISPLAY=:0 DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u lea)/bus" notify-send "Borg Backup Summary ($HOSTNAME)" "$SUMMARY"
fi
```
- Logs output to `/var/log/borg-backup.log`
- Sends a desktop notification with the last summary (shows the computer name)

## Cron Job Setup
Edit root’s crontab:
```bash
sudo crontab -e
```
Add (for daily 2am):
```
0 2 * * * /home/lea/Scripts/backup_borg.sh
```

## Restoring Data
### List Archives
```bash
borg list lea@morse:/home/lea/borg-backups/orin3
```
### Restore Individual Files/Directories
```bash
borg extract lea@morse:/home/lea/borg-backups/orin3::ARCHIVE_NAME path/to/restore
```
### Full System Restore
- Boot from live USB
- Mount root filesystem
- Use `borg extract` as above to restore `/`

## Maintenance
- Prune old backups (optional, add to script):
  ```bash
  borg prune -v --list $REPO --keep-daily=30 --keep-monthly=12 >> "$LOGFILE" 2>&1
  ```
- Check `/var/log/borg-backup.log` and desktop notifications
- Keep Borg key backups safe

## Troubleshooting
- Check `/var/log/borg-backup.log` for errors
- Ensure SSH key-based auth works for root
- Use `borg check` to verify repo integrity
- For notification issues, ensure `libnotify-bin` is installed and script runs in a graphical session

---

**Clone this repo to other machines and update machine-specific paths and repo names as needed.**
