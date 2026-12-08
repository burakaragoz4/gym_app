#!/usr/bin/env bash
# Dumps the database to BACKUP_DIR (default /var/backups/gym_app) and keeps
# the last KEEP_DAYS days. Run daily by install-backup-cron.sh.
set -euo pipefail

backup_dir="${BACKUP_DIR:-/var/backups/gym_app}"
keep_days="${KEEP_DAYS:-14}"
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"

mkdir -p "$backup_dir"
chmod 700 "$backup_dir"
umask 077

timestamp="$(date -u +%Y%m%dT%H%M%SZ)"
backup_file="${backup_dir}/gym_app-${timestamp}.dump"
temporary_file="${backup_file}.tmp"
trap 'rm -f "$temporary_file"' EXIT

kubectl exec --namespace gym-app statefulset/gym-app-postgres -- \
    sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' \
    > "$temporary_file"

# A custom-format dump starts with "PGDMP"; anything else is a failure.
if [ "$(head -c 5 "$temporary_file")" != "PGDMP" ]; then
    printf 'Backup is not a valid dump\n' >&2
    exit 1
fi
mv "$temporary_file" "$backup_file"
trap - EXIT

# Old backups go only after a new one succeeded.
find "$backup_dir" -name 'gym_app-*.dump' -mtime +"$keep_days" -delete

printf 'Database backup created: %s (%s)\n' "$backup_file" "$(du -h "$backup_file" | cut -f1)"

# Exercise videos: one mirror kept up to date (not one copy a day; they are
# large and only ever added or replaced).
volume="$(kubectl get pvc -n gym-app gym-app-media -o jsonpath='{.spec.volumeName}' 2>/dev/null || true)"
if [ -n "$volume" ]; then
    media="$(kubectl get pv "$volume" -o jsonpath='{.spec.local.path}{.spec.hostPath.path}')"
    if [ -d "$media" ]; then
        rsync -a --delete "$media"/ "$backup_dir/media/"
        printf 'Media mirrored: %s\n' "$(du -sh "$backup_dir/media" | cut -f1)"
    fi
fi

