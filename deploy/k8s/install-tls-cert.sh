#!/usr/bin/env bash
# Copies the certbot certificate into the cluster and (re)starts the HTTPS
# proxy. Run as root after the certificate is first issued and after every
# renewal.
set -euo pipefail

cd "$(dirname "$0")/../.."

domain="${1:-gymapi.tbctechstudio.com.tr}"
live_dir="/etc/letsencrypt/live/${domain}"

if [ "$(id -u)" -ne 0 ]; then
    echo "Run this script as root on the K3s server." >&2
    exit 1
fi
if [ ! -f "${live_dir}/fullchain.pem" ] || [ ! -f "${live_dir}/privkey.pem" ]; then
    echo "No certificate found in ${live_dir}." >&2
    exit 1
fi

kubectl create secret tls gym-app-tls \
    --namespace gym-app \
    --cert "${live_dir}/fullchain.pem" \
    --key "${live_dir}/privkey.pem" \
    --dry-run=client \
    -o yaml | kubectl apply -f -

kubectl apply -f deploy/k8s/tls-proxy.yaml
kubectl rollout restart deployment/gym-app-tls-proxy --namespace gym-app
kubectl rollout status deployment/gym-app-tls-proxy \
    --namespace gym-app \
    --timeout=120s

openssl x509 -in "${live_dir}/fullchain.pem" -noout -enddate
