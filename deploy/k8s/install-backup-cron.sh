#!/usr/bin/env bash
# Installs a daily 03:30 database backup on the server. Safe to rerun.
set -euo pipefail

script="$(cd "$(dirname "$0")" && pwd)/backup-postgres.sh"
cat > /etc/cron.d/gym-app-backup <<CRON
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
30 3 * * * root $script >> /var/log/gym_app_backup.log 2>&1
CRON
chmod 644 /etc/cron.d/gym-app-backup
printf 'Daily backup installed: /etc/cron.d/gym-app-backup\n'
