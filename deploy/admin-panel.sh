#!/usr/bin/env bash
# Opens the supervisor panel through an SSH tunnel. The panel is not served
# to the internet (the HTTPS proxy answers 404); only someone who can SSH
# into the server *and* has a supervisor account can reach it.
#
#   ./deploy/admin-panel.sh            # uses the "87" SSH host
#   SSH_HOST=myserver ./deploy/admin-panel.sh
set -euo pipefail

host="${SSH_HOST:-87}"
port="${LOCAL_PORT:-18443}"

echo "Tünel açılıyor: http://127.0.0.1:${port}/admin  (kapatmak için Ctrl+C)"
# The API is reached on the server through a temporary port-forward bound to
# the server's loopback; the SSH tunnel brings that to this Mac's loopback.
( sleep 3; open "http://127.0.0.1:${port}/admin" 2>/dev/null || true ) &
exec ssh -o ExitOnForwardFailure=yes -L "127.0.0.1:${port}:127.0.0.1:${port}" "$host" \
  "kubectl port-forward --address 127.0.0.1 -n gym-app svc/gym-app-api ${port}:8080"
