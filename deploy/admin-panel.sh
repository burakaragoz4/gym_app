#!/usr/bin/env bash
# Opens the supervisor panel through an SSH tunnel. The panel is not served
# to the internet (the HTTPS proxy answers 404); only someone who can SSH
# into the server *and* has a supervisor account can reach it.
#
#   ./deploy/admin-panel.sh            # uses the "87" SSH host
#   SSH_HOST=myserver LOCAL_PORT=18500 ./deploy/admin-panel.sh
set -euo pipefail

host="${SSH_HOST:-87}"
port="${LOCAL_PORT:-18443}"
# A server-side port of its own for every run, so two sessions never clash.
remote=$((20000 + RANDOM % 20000))

echo "Panel: http://127.0.0.1:${port}/admin  (kapatmak için Ctrl+C)"
( sleep 4; open "http://127.0.0.1:${port}/admin" 2>/dev/null || true ) &
# kubectl forwards the API to the server's loopback; SSH brings it here.
exec ssh -o ExitOnForwardFailure=yes -L "127.0.0.1:${port}:127.0.0.1:${remote}" "$host" \
  "kubectl port-forward --address 127.0.0.1 -n gym-app svc/gym-app-api ${remote}:8080"
