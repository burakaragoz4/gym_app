#!/usr/bin/env bash
# Installs the server's daily jobs: a database backup at 03:30 and a
# certificate expiry check at 10:00. Safe to rerun.
set -euo pipefail

dir="$(cd "$(dirname "$0")" && pwd)"
cat > /etc/cron.d/gym-app-backup <<CRON
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
30 3 * * * root ${dir}/backup-postgres.sh >> /var/log/gym_app_backup.log 2>&1
CRON
cat > /etc/cron.d/gym-app-cert-check <<CRON
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
0 10 * * * root ${dir}/check-cert.sh >> /var/log/gym_app_cert_check.log 2>&1
CRON
chmod 644 /etc/cron.d/gym-app-backup /etc/cron.d/gym-app-cert-check
printf 'Installed: /etc/cron.d/gym-app-backup, /etc/cron.d/gym-app-cert-check\n'
