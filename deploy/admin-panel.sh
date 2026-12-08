#!/usr/bin/env bash
# Opens the supervisor panel through an SSH tunnel. The panel is not served
# to the internet (the HTTPS proxy answers 404); only someone who can SSH
# into the server *and* has a supervisor account can reach it.
#
# The tunnel reconnects by itself when the connection drops; Ctrl+C ends it.
#
#   ./deploy/admin-panel.sh            # uses the "87" SSH host
#   SSH_HOST=myserver LOCAL_PORT=18500 ./deploy/admin-panel.sh
set -uo pipefail

host="${SSH_HOST:-87}"
port="${LOCAL_PORT:-18443}"

if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "Port $port zaten kullanımda; panel başka bir pencerede açık olabilir." >&2
  echo "Farklı port için: LOCAL_PORT=18500 ./deploy/admin-panel.sh" >&2
  exit 1
fi

trap 'echo; echo "Panel tüneli kapatıldı."; exit 0' INT TERM
echo "Panel: http://127.0.0.1:${port}/admin"
echo "Bu pencere açık kaldıkça panel çalışır. Kapatmak için Ctrl+C."
( sleep 4; open "http://127.0.0.1:${port}/admin" 2>/dev/null || true ) &

while true; do
  # A server-side port of its own for every connection, so sessions never
  # clash; kubectl forwards the API there and SSH brings it to this Mac.
  remote=$((20000 + RANDOM % 20000))
  ssh -o ExitOnForwardFailure=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=3 \
    -L "127.0.0.1:${port}:127.0.0.1:${remote}" "$host" \
    "exec kubectl port-forward --address 127.0.0.1 -n gym-app svc/gym-app-api ${remote}:8080"
  echo "$(date +%H:%M:%S) Bağlantı koptu, 3 saniye içinde yeniden bağlanılıyor…" >&2
  sleep 3
done
