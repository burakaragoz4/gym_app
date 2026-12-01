#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

backup_dir="backups"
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
mv "$temporary_file" "$backup_file"
trap - EXIT

printf 'Database backup created: %s\n' "$backup_file"
