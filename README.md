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

Script root'a özel dosyalarda rastgele PostgreSQL parolası ve antrenör API anahtarı üretir, Kubernetes Secret oluşturur, ayrı veritabanını ve API imajını kurar. Parola Git'e yazılmaz. API, veritabanı ve API servisleri cluster içindedir; hiçbir uygulama portu internete açılmaz.

Kontrol:

```sh
kubectl get pods,services,persistentvolumeclaims -n gym-app
kubectl port-forward -n gym-app service/gym-app-api 18080:8080
```

Port-forward açıkken ayrı terminalde `curl http://127.0.0.1:18080/readyz` çalıştır. Mobil uygulamaya dışarıdan erişim için daha sonra domain ve HTTPS ingress/reverse proxy kurulmalıdır.

### Veri ve yedek

PostgreSQL, K3s'in `local-path` storage class'ında 5 GiB persistent volume kullanır. `gym-app` namespace'ini veya PVC'yi silmek veriyi silebilir. Yedek almak için:

```sh
bash deploy/k8s/backup-postgres.sh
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
  --dart-define=API_BASE_URL=http://SUNUCU_IP:30080 \
  --dart-define=API_TOKEN=ANTRENOR_ANAHTARI
```

`API_BASE_URL` verilmezse uygulama kaydedilmeyen örnek verilerle açılır (testler de böyle çalışır).

**Geçici durum:** domain ve HTTPS kurulana kadar API, `deploy/k8s/api-nodeport-temporary.yaml` ile 30080 portundan şifresiz HTTP olarak açılır ve iOS uygulamasında şifresiz bağlantıya izin verilir (`ios/Runner/Info.plist` içindeki `NSAppTransportSecurity`). Domain geldiğinde ikisi de kaldırılmalı ve antrenör anahtarı yenilenmelidir; anahtar derlenmiş uygulamanın içinde de bulunduğu için uygulama dosyası paylaşılmamalıdır.
