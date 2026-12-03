# Gym uygulaması

Flutter iOS/Android uygulaması, Flutter Web paneli ve Rust backend.

## Mevcut sunucuya dağıtım (K3s)

Sunucuda zaten çalışan K3s'i kullanıyoruz; mevcut PostgreSQL/Redis servislerine dokunulmaz. Gym uygulaması için `gym-app` namespace'inde ayrı PostgreSQL ve API çalışır. Sunucuda K3s, `kubectl`, Buildah ve OpenSSL gerekir.

Özel GitHub deposunu sunucuya read-only deploy key ile çek:

```sh
GIT_SSH_COMMAND='ssh -i /root/.ssh/gym_app_repo_deploy -o IdentitiesOnly=yes -o UserKnownHostsFile=/root/.ssh/known_hosts_gym_app' \
  git clone --branch main git@github.com:burakaragoz4/gym_app.git /opt/gym_app
```

Ardından root olarak:

```sh
cd /opt/gym_app
bash deploy/k8s/deploy.sh
```

Script root'a özel dosyalarda rastgele PostgreSQL parolası ve antrenör API anahtarı üretir, Kubernetes Secret oluşturur, ayrı veritabanını ve API imajını kurar. Parola Git'e yazılmaz. API, veritabanı ve API servisleri cluster içindedir; dışarıya yalnızca HTTPS (8443) açılır.

Kontrol:

```sh
kubectl get pods,services,persistentvolumeclaims -n gym-app
kubectl port-forward -n gym-app service/gym-app-api 18080:8080
```

Port-forward açıkken ayrı terminalde `curl http://127.0.0.1:18080/readyz` çalıştır. Mobil uygulamaya dışarıdan erişim için daha sonra domain ve HTTPS ingress/reverse proxy kurulmalıdır.

### Veri ve yedek

PostgreSQL, K3s'in `local-path` storage class'ında 5 GiB persistent volume kullanır. `gym-app` namespace'ini veya PVC'yi silmek veriyi silebilir.

Sunucuda her gün 03:30'da otomatik yedek alınır (`/var/backups/gym_app`, son 14 gün saklanır, log: `/var/log/gym_app_backup.log`). Her gün 10:00'da HTTPS sertifikasının bitiş tarihi de kontrol edilir; 30 günden az kalınca antrenöre haftada bir uygulama bildirimi gider (log: `/var/log/gym_app_cert_check.log`). Zamanlamaları bir kez kurmak ve elle yedek almak için:

```sh
bash deploy/k8s/install-cron.sh
bash deploy/k8s/backup-postgres.sh
```

Geri yüklemek için (mevcut veriyi yedekteki ile değiştirir):

```sh
kubectl exec -i -n gym-app statefulset/gym-app-postgres -- \
    sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists' \
    < /var/backups/gym_app/gym_app-<zaman>.dump
```

Yedekler hassas veri içerir; güvenli başka bir konumda da sakla. `kubectl delete namespace gym-app` komutunu yedek almadan çalıştırma.

## Yerel Docker Compose (isteğe bağlı)

K3s kullanmayan yerel geliştirme ortamlarında `bash deploy/up.sh` ile PostgreSQL ve API başlatılabilir. Bu yöntem mevcut sunucunun K3s dağıtımının yerine geçmez.

## Mevcut API kapsamı

Backend'de antrenörün kullandığı `/v1` API'si bulunuyor: üyeler, özel dersler (çakışma veritabanında engellenir), üyeye özel antrenman planı ve ölçümler. Uçların listesi `backend/README.md` dosyasındadır.

Firebase girişi eklenene kadar bu API geçici olarak tek bir antrenör anahtarıyla korunur. `deploy/k8s/deploy.sh` anahtarı sunucuda `/root/.config/gym_app/api.env` dosyasına rastgele üretir; Git'e yazılmaz. Üye girişi, davet linki, diyet ve bildirim uçları henüz uygulanmamıştır. ## Mobil uygulamayı API'ye bağlama

Uygulama adresi ve anahtarı derleme sırasında alır; ikisi de Git'e yazılmaz:

```sh
flutter run --release \
  --dart-define=API_BASE_URL=https://gymapi.tbctechstudio.com.tr:8443 \
  --dart-define=API_TOKEN=ANTRENOR_ANAHTARI
```

`API_BASE_URL` verilmezse uygulama kaydedilmeyen örnek verilerle açılır (testler de böyle çalışır).

API, `deploy/k8s/tls-proxy.yaml` içindeki ters vekil üzerinden `https://gymapi.tbctechstudio.com.tr:8443` adresinden sunulur; 80 ve 443 portları kullanılmaz. Antrenör anahtarı derlenmiş uygulamanın içinde bulunduğu için uygulama dosyası paylaşılmamalıdır.

### Sertifika yenileme

Sertifika Let's Encrypt'ten DNS doğrulamasıyla alınır ve 90 gün geçerlidir. 80/443 kullanılmadığı için yenileme otomatik değildir. Sunucuda root olarak:

```sh
certbot certonly --manual --preferred-challenges dns \\
  --manual-auth-hook /root/.config/gym_app/acme-dns-hook.sh \\
  -d gymapi.tbctechstudio.com.tr --force-renewal
```

Komut beklerken `/root/.config/gym_app/acme-txt-value` dosyasındaki değeri DNS sağlayıcısında `_acme-challenge.gymapi` adlı TXT kaydına yaz (eski değeri değiştir). Sertifika gelince `bash deploy/k8s/install-tls-cert.sh` çalıştır.
