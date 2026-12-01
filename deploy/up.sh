#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v docker >/dev/null 2>&1; then
    echo "Docker is required. Install Docker Engine and the Compose plugin first." >&2
    exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
    echo "Docker Compose plugin is required." >&2
    exit 1
fi

if [ ! -f .env ]; then
    if ! command -v openssl >/dev/null 2>&1; then
        echo "OpenSSL is required to generate the database password." >&2
        exit 1
    fi

    umask 077
    postgres_password="$(openssl rand -hex 32)"
    cat > .env <<EOF
POSTGRES_DB=gym_app
POSTGRES_USER=gym_app
POSTGRES_PASSWORD=${postgres_password}
API_BIND_ADDRESS=127.0.0.1
API_PORT=8080
EOF
    echo "Created .env with a generated database password."
fi

if ! grep -q '^TRAINER_API_TOKEN=' .env; then
    if ! command -v openssl >/dev/null 2>&1; then
        echo "OpenSSL is required to generate the trainer API token." >&2
        exit 1
    fi
    printf 'TRAINER_API_TOKEN=%s\n' "$(openssl rand -hex 32)" >> .env
    echo "Added a generated trainer API token to .env."
fi

chmod 600 .env
docker compose config --quiet
docker compose up --build -d
docker compose ps
