#!/bin/bash

# Borg backup script for current machine
# Logs output to /var/log/borg-backup.log

HOSTNAME=$(hostname)
LOGFILE="/var/log/borg-backup.log"
REPO="lea@morse:/home/lea/borg-backups/$HOSTNAME"
EXCLUDES="--exclude /proc --exclude /tmp --exclude /dev --exclude /sys --exclude /run --exclude /mnt --exclude /media --exclude /lost+found"

# Create a new backup archive with current date/time

# Run Borg backup and log output
borg create --progress --stats $REPO::"$(date +%Y-%m-%dT%H:%M:%S)" / $EXCLUDES >> "$LOGFILE" 2>&1

# Extract last info block and send desktop notification
SUMMARY=$(awk '/^Repository:/, /^-+$/' "$LOGFILE" | tail -n 30)
if command -v notify-send >/dev/null; then
	export DISPLAY=:0
	export XAUTHORITY=/home/lea/.Xauthority
	sudo -u lea DISPLAY=:0 DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u lea)/bus" notify-send "Borg Backup Summary ($HOSTNAME)" "$SUMMARY"
fi

# Optional: Prune old backups (keep last 30 daily, 12 monthly)
# borg prune -v --list $REPO --keep-daily=30 --keep-monthly=12 >> "$LOGFILE" 2>&1
