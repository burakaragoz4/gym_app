#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."

if [ "$(id -u)" -ne 0 ]; then
    echo "Run this script as root on the K3s server." >&2
    exit 1
fi

for tool in k3s kubectl buildah openssl; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Required tool is missing: $tool" >&2
        exit 1
    fi
done

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Run this script from a checked-out gym_app repository." >&2
    exit 1
fi

secret_dir="/root/.config/gym_app"
secret_file="${secret_dir}/database.env"
install -d -m 700 "$secret_dir"

if [ ! -f "$secret_file" ]; then
    database_password="$(openssl rand -hex 32)"
    umask 077
    cat > "$secret_file" <<EOF
POSTGRES_DB=gym_app
POSTGRES_USER=gym_app
POSTGRES_PASSWORD=${database_password}
DATABASE_URL=postgres://gym_app:${database_password}@gym-app-postgres:5432/gym_app
EOF
    chmod 600 "$secret_file"
    echo "Generated a private database credential file."
fi

# Optional API settings, e.g. BOOTSTRAP_TRAINER_UID=<Firebase user id> to make
# that Firebase user the trainer on first sign-in.
api_secret_file="${secret_dir}/api.env"
if [ ! -f "$api_secret_file" ]; then
    install -m 600 /dev/null "$api_secret_file"
fi

kubectl apply -f deploy/k8s/namespace.yaml
kubectl create secret generic gym-app-api \
    --namespace gym-app \
    --from-env-file "$api_secret_file" \
    --dry-run=client \
    -o yaml | kubectl apply -f -
# Firebase service account (JSON) for push notifications, if provided.
fcm_file="${secret_dir}/fcm-service-account.json"
if [ -f "$fcm_file" ]; then
    kubectl create secret generic gym-app-fcm \
        --namespace gym-app \
        --from-file "service-account.json=${fcm_file}" \
        --dry-run=client \
        -o yaml | kubectl apply -f -
fi
kubectl create secret generic gym-app-database \
    --namespace gym-app \
    --from-env-file "$secret_file" \
    --dry-run=client \
    -o yaml | kubectl apply -f -

kubectl apply -f deploy/k8s/postgres.yaml
kubectl rollout status statefulset/gym-app-postgres \
    --namespace gym-app \
    --timeout=180s

image="localhost/gym-app-api:latest"
image_archive="$(mktemp /tmp/gym-app-api.XXXXXX.tar)"
trap 'rm -f "$image_archive"' EXIT

buildah bud --isolation chroot --format docker --tag "$image" backend
buildah push "$image" "docker-archive:${image_archive}:${image}"
k3s ctr images import "$image_archive"

kubectl apply -f deploy/k8s/api.yaml
# The image tag never changes, so applying the manifest alone keeps the old pod.
kubectl rollout restart deployment/gym-app-api --namespace gym-app
kubectl rollout status deployment/gym-app-api \
    --namespace gym-app \
    --timeout=180s
kubectl get pods,services,persistentvolumeclaims --namespace gym-app

trap - EXIT
rm -f "$image_archive"
