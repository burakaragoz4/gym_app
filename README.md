# Gym uygulaması

Flutter mobil uygulaması, Flutter Web paneli ve Rust backend.

## Sunucuya kurulum

Sunucuda Docker Engine, Docker Compose plugin'i ve OpenSSL kurulu olmalı. Proje klasörünü sunucuya kopyaladıktan sonra:

```sh
bash deploy/up.sh
```

Komut ilk çalıştırmada `.env` dosyasını oluşturur, PostgreSQL parolasını rastgele üretir, backend imajını derler ve PostgreSQL/API servislerini başlatır. Backend ilk açılışta SQLx migration'larını uygular.

API varsayılan olarak `127.0.0.1:8080` adresine bağlanır. Bu güvenli varsayılan, sunucuda yerel reverse proxy kurulana kadar dışarıya açık değildir. `API_BIND_ADDRESS=0.0.0.0` ayarını HTTPS ve güvenlik duvarı yapılandırması olmadan kullanmayın.

Durumu kontrol etmek için:

```sh
docker compose ps
curl http://127.0.0.1:8080/healthz
curl http://127.0.0.1:8080/readyz
```

PostgreSQL verisi `postgres_data` adlı kalıcı Docker volume'ünde tutulur. `docker compose down` servisleri durdurur ama veriyi korur. `docker compose down -v` volume'ü siler; yedek almadan çalıştırmayın.

Veritabanı yedeği almak için:

```sh
bash deploy/backup-postgres.sh
```

Yedekler `backups/` altında oluşturulur ve Git'e eklenmez. Yedek dosyaları hassas kişisel veri içerebilir; erişimini sınırlandırın ve sunucu arızasına karşı güvenli başka bir konumda kopyasını tutun.

## Mevcut kapsam

Şu an sunucu paketi PostgreSQL, başlangıç hesap şeması ve Rust API'nin liveness/readiness uçlarını içerir. Üyelik, davet, antrenman ve diğer işlevsel API uçları henüz uygulanmamıştır. API'yi internete açmadan önce HTTPS reverse proxy ve uygulama kimlik doğrulaması tamamlanmalıdır.
