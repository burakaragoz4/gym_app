#!/usr/bin/env bash
# Warns the trainer in the app when the HTTPS certificate is about to expire.
# The certificate comes from a manual DNS challenge, so it cannot renew
# itself; a push notification is the reminder. At most one per week.
set -euo pipefail

domain="${1:-gymapi.tbctechstudio.com.tr}"
warn_days="${WARN_DAYS:-30}"
cert="/etc/letsencrypt/live/${domain}/fullchain.pem"
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"

end="$(openssl x509 -in "$cert" -noout -enddate | cut -d= -f2)"
days_left=$(( ($(date -d "$end" +%s) - $(date +%s)) / 86400 ))
printf '%s: certificate for %s expires in %d days\n' "$(date -Is)" "$domain" "$days_left"
[ "$days_left" -gt "$warn_days" ] && exit 0

if [ "$days_left" -le 0 ]; then
    body="HTTPS sertifikasının süresi doldu; uygulama sunucuya bağlanamıyor. Hemen yenilenmeli."
else
    body="HTTPS sertifikasının bitmesine ${days_left} gün kaldı. Yenilemek için DNS kaydı gerekiyor."
fi

# Values are fixed text and a number, so inlining them in SQL is safe.
kubectl exec -i --namespace gym-app statefulset/gym-app-postgres -c postgres -- \
    sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -q' <<SQL
INSERT INTO notifications (account_id, title, body, kind)
SELECT a.id, 'Sertifika yenilenmeli', '${body}', 'general'
FROM accounts a
WHERE a.role = 'trainer' AND a.is_active
  AND NOT EXISTS (
      SELECT 1 FROM notifications n
      WHERE n.account_id = a.id AND n.title = 'Sertifika yenilenmeli'
        AND n.created_at > NOW() - INTERVAL '6 days'
  );
SQL
