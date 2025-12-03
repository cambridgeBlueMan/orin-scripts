## Appendix: orin2 Setup and Troubleshooting

### Summary of Issues and Solutions

On orin2, additional steps were required to get Borg working reliably for full system backups with minimal security concerns. The following details the process and lessons learned:

- **Repository Initialization:**
   - The repository was re-initialized with `--encryption=none` to avoid all passphrase and trust prompt issues, as security was not a concern for this data.
   - Command used:
      ```bash
      borg init --encryption=none lea@morse:/home/lea/borg-backups/orin2
      ```

- **Trust Prompt (Unencrypted Repository):**
   - When accessing a new unencrypted repository, Borg prompts:
      ```
      Warning: Attempting to access a previously unknown unencrypted repository!
      Do you want to continue? [yN]
      ```
   - This prompt must be answered interactively as root (not via cron or script). Once you answer `y`, Borg caches the trust and future runs (including cron) will not prompt again.

- **Root Environment and sudo -i:**
   - To ensure Borg caches trust for the correct user, run the trust command in a true root login shell:
      ```bash
      sudo -i
      borg info lea@morse:/home/lea/borg-backups/orin2
      ```
      - `sudo -i` starts a root login shell, ensuring the environment (especially HOME) matches what cron uses for root.
      - Only in this environment will Borg cache trust in `/root/.config/borg/security/` for root.

- **Manual Backup Before Cron:**
   - Always run a manual backup as root first to confirm everything works and trust is cached:
      ```bash
      sudo bash /home/lea/orin-scripts/backup_borg.sh
      ```
   - Only then set up the cron job for automated backups.

- **SSH Key Authentication:**
   - Ensure passwordless SSH from orin2 to morse as the backup user (lea) is working, or Borg will fail to connect non-interactively.

- **General Advice:**
   - If you see repeated trust prompts or aborts, check the contents and permissions of `/root/.config/borg/security/`.
   - Always use a real terminal (not VS Code) for interactive Borg commands and crontab editing.

These steps resolved all issues on orin2 and enabled reliable, unattended full system backups with Borg.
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
Script: `/home/lea/orin-scripts/backup_borg.sh`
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

### Editing crontab with nano (not VS Code)
By default, `crontab -e` may try to open in VS Code. To force nano as the editor, use:
```bash
sudo EDITOR=nano crontab -e
```
This ensures crontab opens in nano, which is more reliable in terminal environments.

Add your cron job (for daily 2am):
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

### Borg repository trust prompt
If you see:
```
Warning: Attempting to access a previously unknown unencrypted repository!
Do you want to continue? [yN] Aborting.
Cache initialization aborted
```
Run the following command manually as root (or the user running the backup) and answer `y` to trust the repository:
```bash
sudo -E borg info lea@morse:/home/lea/borg-backups/<hostname>
```
This will cache the trust so future backups (including cron jobs) run non-interactively.

### Borg passphrase automation
For encrypted repositories, Borg requires a passphrase. Do **not** store this in your script or version control. Instead, set it in your environment before running the script:
```bash
export BORG_PASSPHRASE='your-passphrase'
sudo -E bash /home/lea/orin-scripts/backup_borg.sh
```
Or use a secrets manager or BORG_PASSCOMMAND for better security.

### Editor issues (nano in VS Code)
Running `nano` in a VS Code terminal can be problematic (display/input issues). Always run `nano` from a proper terminal (outside VS Code) for best results, especially when editing crontab or system files.

---

**Clone this repo to other machines and update machine-specific paths and repo names as needed.**
