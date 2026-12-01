# Gym Uygulaması — Ürün ve Teknik Gereksinimler

> Bu belge, Flutter gym uygulamasının ürün kapsamını ve sonraki geliştirme adımlarını başka bir geliştiriciye veya yapay zekâya aktarabilmek için hazırlanmıştır. Karara bağlanmamış konular **Karar bekliyor** olarak işaretlenmiştir; bunlar kesin gereksinim gibi varsayılmamalıdır.

## 1. Ürün özeti

Tek bir trainer'ın üyelerini, haftalık çalışma planını, özel derslerini, ölçümlerini, diyetlerini ve antrenman programlarını yönetebildiği bir mobil uygulama. Üyeler yalnızca kendilerine ait bilgileri görüntüler ve gerekli olduğu yerde kendi kayıtlarını oluşturur.

**Birincil kullanıcı:** Trainer. Uygulamanın yönetim ve içerik oluşturma deneyimi öncelikle trainer'ın işini hızlandırmalıdır.
**İkincil kullanıcı:** Üye. Üye deneyimi kendi programına ve ilerlemesine kolay erişim sağlamalıdır.

## 2. Kullanıcı rolleri ve hesaplar

### Platform yöneticisi / Supervisor

- Uygulamayı geliştiren/işleten kişi için ayrı ve herkese açık olmayan yönetici erişimi bulunur.
- Yönetici, trainer ve üyeleri yönetebilir; marka ve izin verilen tema ayarlarını web panelinden değiştirebilir.
- Yönetici rolü trainer rolünden ayrıdır. Bu rolün oluşturulması ve ilk güvenli kurulum yöntemi kararlaştırılmalıdır.

### Trainer

- Şu an için tek trainer vardır.
- Trainer için herkese açık kayıt (register) ekranı bulunmaz.
- İlk trainer hesabı güvenli bir kurulum/seed süreciyle oluşturulur; parolası kaynak koda yazılmaz.
- Trainer, üyeleri oluşturur ve yönetir.
- Trainer mobil uygulamaya ve web paneline giriş yapabilmelidir.

### Üye

- Üyeler trainer'ın WhatsApp üzerinden göndereceği davet linkiyle kayıt olur.
- Üyeye ait login, register, çıkış ve “şifremi unuttum” akışları olmalıdır.
- Her üye yalnızca kendi ölçümlerini, diyetini, antrenmanlarını ve özel ders kayıtlarını görebilmelidir.

### Yetkilendirme ilkesi

- Ekranları gizlemek tek başına erişim kontrolü değildir. Yetki backend tarafında da doğrulanmalıdır.
- Trainer yönetim işlemlerini yapabilir; üye sadece kendi verisine erişebilir.
- Platform yöneticisi trainer yönetimi ve platform ayarlarına erişebilir; bu yetkiler trainer'a otomatik verilmemelidir.
- Üye, trainer tarafından atanan ölçüm/diyet/antrenman kayıtlarını değiştiremez; üyelerin özel ders ekleme ve düzenleme yetkisi ayrıca kararlaştırılacaktır.
- Trainer hesabı üye kayıt akışından oluşturulamamalıdır.

## 3. Ana özellikler

### 3.1 Trainer haftalık programı

- Haftanın günleri ve trainer'ın çalışma saatleri görüntülenir.
- Hafta içi ve hafta sonu saatleri ayrı ayrı ayarlanabilir; gün bazında istisna veya çalışma dışı gün tanımlanması desteklenmelidir.
- Program Excel benzeri yoğun bir tablo olmak zorunda değildir. Mobilde rahat kullanılacak haftalık takvim/gün listesi ve saat blokları tercih edilir.
- Trainer saat bloklarına girerek yapılacaklar (todo) ve not ekleyebilir.
- Program kayıtları gün/saat ve isteğe bağlı başlık, not, tamamlandı durumu gibi alanları içerebilir.
- Takvim görünümü farklı ekran boyutlarında kullanılabilir olmalı; küçük ekranda yatay kaydırmaya mahkûm bırakılmamalıdır.

### 3.2 Üye yönetimi

- Trainer üye listesini görebilir, üyeyi arayabilir ve üye detayına girebilir.
- Trainer üye hesabı oluşturabilir, üyeyi düzenleyebilir ve üyeliğini pasife alabilir.
- Üye profilinde ilgili özel dersler, ölçümler, diyet ve antrenman programı bölümleri bulunur.
- Üyelerin birbirlerinin profil veya sağlık/ilerleme bilgilerine erişimi olmamalıdır.

### 3.3 Özel dersler

- Üyeler kendi hesaplarından özel ders kaydı oluşturabilir.
- Üye tarafından oluşturulan ders talebi trainer onayına gider; onay, ret ve değişiklikler için ilgili kişilere bildirim gönderilir.
- Trainer dersleri üye ve tarih/saat bilgisiyle görüntüleyip onaylayabilmelidir.
- Üye iptal veya değişiklik talebi de gönderebilir; bu talepler trainer onayıyla sonuçlanır.
- Trainer tarafından eklenen ders doğrudan onaylı olabilir; üye tarafından eklenen ders talep olarak oluşturulur.
- Yeni talep ve durum değişikliklerinde uygulama içi bildirim ve push bildirim gönderilir.
- Çakışan dersler backend tarafından engellenmelidir; eşzamanlı taleplerde de tutarlılık korunmalıdır.

### 3.4 Ölçüm ve ilerleme takibi

- Trainer, üyeye özel ölçüm kaydı oluşturur.
- Ölçümler tarih, seçilebilir ölçüm alanları ve ilgili değerleri taşıyabilir. Alanlar trainer'ın bir listeden seçebileceği şekilde tasarlanmalıdır.
- Trainer ölçüm kaydına fotoğraf da ekleyebilir; fotoğrafla kayıt, yapılandırılmış ölçüm alanlarına alternatif veya ek olabilir.
- İlk ölçüm alanı önerileri: kilo (kg), boy (cm), bel/kalça/göğüs/kol/bacak çevresi (cm), yağ oranı (%). Trainer kayıtları düzenleyebilir.
- BMI gibi türetilebilir değerler girilen ölçümlerden hesaplanmalı, tıbbi tanı gibi sunulmamalıdır.
- Üye yalnızca kendi ölçüm geçmişini ve ilerleme görünümünü görür.
- Geçmiş ölçümler kronolojik listelenebilir ve zaman içindeki değişim anlaşılır şekilde gösterilebilir.
- Bu veriler kişisel/sağlıkla ilişkili olabileceğinden erişim en az yetki ilkesiyle sınırlandırılmalı; loglarda gereksiz hassas veri tutulmamalıdır.
- Fotoğraflar özel medya olarak saklanmalıdır. Ölçüm alanları başlangıç önerisidir; ihtiyaç oldukça genişletilebilir.

### 3.5 Diyet planları

- Trainer, üyeye gün gün ve öğün öğün diyet planı atayabilir.
- Planlar üyeye özel olabilir; aynı planın birden çok üyeye atanması yararlıysa ortak şablon desteği eklenebilir, ancak bu **Karar bekliyor** ve MVP şartı değildir.
- Öğün kaydı başlık, açıklama/yemek içeriği ve isteğe bağlı saat/not içerebilir.
- Üye profiline alerji bilgisi ve beslenmeyle ilgili notlar eklenebilmelidir.
- Üye alerji/beslenme notlarını güncelleyebilir; trainer bu bilgileri plan hazırlarken görür.
- Üye güncel ve geçmiş diyet planlarını görüntüler. Yeni plan atanırken eski plan saklanır, üzerine yazılmaz.
- Üye öğünleri tamamlandı olarak işaretleyebilir.

### 3.6 Antrenman programları

- Trainer, üyeye özel antrenman planı hazırlar ve atar.
- Plan haftanın günlerine veya antrenman oturumlarına ayrılabilir.
- Her hareket en azından ad, set ve tekrar bilgisi içerir; isteğe bağlı açıklama/not, fotoğraf veya video eklenebilir.
- Hareketlerde dinlenme süresi tanımlanabilir; trainer tekrar kullanılabilir bir hareket kütüphanesinden seçim yapabilir.
- Set/tekrar gösterimi esnek olmalıdır (ör. farklı setlerde farklı tekrarlar veya tekrar aralığı gerekebilir; kesin veri biçimi **Karar bekliyor**).
- Üye kendisine atanmış planı ve hareket medyalarını görüntüler.
- Üye hareketi tamamlandı olarak işaretleyebilir ve gerçekleşen set/tekrar değerlerini kaydedebilir.
- Fotoğraf/video alanları opsiyoneldir; medya erişimi yetkilendirilmiş olmalı ve dosya yükleme boyutu/türü sınırlandırılmalıdır.

## 4. UX ve görsel tasarım yönü

Arayüz trainer'ın günlük işlerini az dokunuşla yapmasına, üyelerin ise kendilerine atanmış içerikleri kolayca bulmasına odaklanmalıdır.

### Trainer ana ekranı

- Bugünün takvimi/özel dersleri ve ilgili notları öne çıkar.
- Üyelere ve program oluşturma akışlarına hızlı erişim ver.
- Çok kullanılan eylemleri (üye ekle, ölçüm ekle, plan ata) görünür ve erişilebilir tut.
- Boş durumlarda ne yapılacağını açıklayan kısa yönlendirmeler göster.

### Önerilen gezinme

- **Trainer:** Ana sayfa, Takvim/Program, Üyeler, Profil/Ayarlar.
- **Üye:** Ana sayfa, Antrenman, Beslenme, Ölçümler, Profil.
- Rol bazlı başlangıç ekranı ve gezinme kullan; üye arayüzüne trainer yönetim araçlarını karıştırma.
- iOS/Android uygulamalarına ek olarak web paneli olmalıdır. Trainer web panelini de kullanabilir; platform yöneticisinin yönetim ve tema ayarları bu panelden yapılır.
- Ekranlarda net Türkçe metinler, tutarlı tarih/saat biçimi ve erişilebilir dokunma alanları kullan.
- Tasarım modern, temiz ve güven veren olmalı; okunabilirlik ve kullanım kolaylığı süslemelerin önünde gelir.
- Marka adı ve görsel kimlik daha sonra belirlenecektir.
- Renk paleti/tema değiştirilebilir olmalıdır. Web panelinden değiştirilecek ayarların kapsamı tema token'ları (renkler, tipografi gibi) ile sınırlandırılmalı; bu ayar uygulama kodunu uzaktan değiştirmemelidir.
- Koyu tema ilk sürüme dahildir; renk ve tema ayarları panelden yönetilebilir.

## 5. Teknik çerçeve ve mimari notlar

- İstemci Flutter/Dart'tır. Mevcut depo yeni oluşturulmuş Flutter başlangıç projesidir.
- Mevcut başlangıç ekranı sayaç demo ekranıdır; gerçek ürün özellikleri henüz uygulanmamıştır.
- Backend ürün sahibinin kendi sunucusunda çalışmalı ve Rust ile geliştirilmelidir.
- Web paneli Flutter Web olarak geliştirilecek; mobil istemci ve web paneli aynı Rust API'sini kullanacaktır.
- Önerilen backend temeli Rust + Axum, PostgreSQL + SQLx ve SQLx migration'larıdır.
- PostgreSQL kalıcı ve yetkili veri kaynağıdır. Redis ilk sürümde zorunlu değildir; ihtiyaç kanıtlanırsa cache, hız sınırı veya arka plan işleri için eklenir, PostgreSQL'in yerine kullanılmaz.
- Öneri: Firebase Authentication parola/oturum yönetimi ve parola sıfırlama için; Rust API her istekte Firebase ID token'ını doğrular ve rol/kaynak yetkisini PostgreSQL'den uygular. Firebase'in proje, fiyatlandırma ve veri konumu üretim öncesi teyit edilmelidir.
- Firebase Cloud Messaging (FCM) push bildirimleri için kullanılır; uygulama içi bildirimler PostgreSQL'de saklanır.
- Deployment önerisi: self-hosted Docker Compose, HTTPS reverse proxy, secret yönetimi ve sağlık kontrolleri. Domain ve gerçek sunucu bilgileri sonra belirlenir.
- Backend; güvenli rol/üye bazlı erişim, parola sıfırlama, ilişkisel veriler, bildirimler ve medya yüklemeyi desteklemelidir.
- Uygulama katmanları auth, veri erişimi, modeller ve ekranlar arasında anlaşılır biçimde ayrılmalı; backend'e özgü sorgular UI widget'larına dağılmamalıdır.
- Ölçüm, diyet ve antrenman kayıtları üye kimliğiyle ilişkilendirilmeli; listeleme ve yazma işlemleri backend yetki kurallarına tabi olmalıdır.
- Mobil uygulama ve web paneli aynı backend API'sini kullanmalıdır; rol ve yetki kontrolleri backend'de uygulanmalıdır.
- Yerel veritabanı hızlı açılış ve çevrimdışı görüntüleme için kullanılabilir; sunucudaki PostgreSQL tek doğruluk kaynağıdır. Yerel/sunucu eşitlemesi ve çakışma çözümü tasarlanmalıdır.
- Oturum bilgileri iOS Keychain/Android Keystore tabanlı güvenli saklamada tutulmalıdır. Face ID/parmak izi sadece cihazda saklı oturumu açan kolaylık kilididir; biyometrik veri sunucuya gönderilmez.
- Fotoğraf/video ilk sürüm kapsamındadır. Dosyalar PostgreSQL dışında özel erişimli S3-uyumlu object storage'da (self-host için MinIO değerlendirilebilir) saklanır. API yetki kontrolünden sonra kısa ömürlü erişim sağlamalıdır.
- Görseller için yeniden boyutlandırma/uygun format ve thumbnail; videolar için tür ve boyut sınırı uygulanmalıdır. Gzip görsel/video sıkıştırma yöntemi değildir.
- Yedekleme sunucuda tutulabilir; disk/sunucu arızasına karşı ikinci, tercihen farklı lokasyonda şifreli kopya önerilir. Saklama süresi ürün sahibi tarafından yönetilir; disk kullanım alarmı ve geri yükleme testi gerekir.

### A2UI ve mağaza güncellemesi olmadan değişiklik

- A2UI, kendi başına backend veya uzaktan uygulama güncelleme servisi değildir.
- İlk sürümde dinamik UI/A2UI zorunlu değildir. Öncelik güvenli veri modeli ve kullanılabilir sabit Flutter ekranlarıdır.
- İleride uzaktan değiştirilebilir içerik veya sınırlı ekran düzeni istenirse, uygulamada zaten bulunan güvenli bileşenlerden oluşan server-driven UI değerlendirilebilir.
- Yeni uygulama kodunu uzaktan indirip çalıştırmak yerine, değiştirilebilir metin/tema/içerik veya izin verilen UI yapılandırmaları kullanılmalıdır. Uygulama davranışını kökten değiştiren özellikler için mağaza güncellemesi gerekebilir.
- Web panelinden değişen renk/tema ayarları yapılandırma olarak mobil istemciye sunulabilir; bu, yeni Flutter ekranı veya uygulama kodunun güncellemesiz eklenebileceği anlamına gelmez.

## 6. Önerilen MVP sıralaması

1. **Ürün kararları ve tasarım:** Roller, davet akışı, özel ders onayı, ölçüm alanları, Rust servis mimarisi ve panel kapsamını netleştir.
2. **Temel altyapı:** Backend projesi, auth, rol/üyelik modeli ve erişim kuralları.
3. **Trainer temel akışları:** Üye oluşturma/yönetme ve trainer ana ekranı.
4. **Haftalık program:** Çalışma saatleri, saat blokları, todo ve notlar.
5. **Üye deneyimi:** Giriş, kendi ana ekranı ve özel ders akışı.
6. **Üye içerikleri:** Ölçümler, gün/öğün bazlı diyet ve gün/hareket bazlı antrenman planları.
7. **Medya ve sağlamlaştırma:** Fotoğraf/video yükleme, hata/boş/yükleniyor durumları, erişim kontrolleri ve testler.

Bu sıralama öneridir; ürün sahibiyle kapsam ve öncelik doğrulanmalıdır.

## 7. MVP kabul ölçütleri

- Üye kayıt akışı trainer rolü oluşturamaz.
- Üye davet linkiyle kayıt olabilir; linkin geçerliliği ve kullanımı backend tarafından doğrulanır.
- Platform yöneticisi, trainer ve üye yetkileri birbirinden ayrıdır.
- Trainer üye ekleyebilir ve üye detayını açabilir.
- Bir üye başka bir üyenin özel dersini, ölçümünü, diyetini veya antrenmanını okuyamaz/değiştiremez.
- Trainer hafta içi/hafta sonu çalışma saatlerini yönetebilir ve program saatlerine todo/not ekleyebilir.
- Üye özel ders talebi ve iptal/değişiklik talebi oluşturabilir; trainer bu talepleri onaylayabilir veya reddedebilir.
- Trainer ölçüm, diyet ve antrenman içeriğini belirli bir üyeye atayabilir.
- Fotoğraf/video yetkilendirilmiş biçimde yüklenip gösterilebilir.
- Web paneli ve mobil uygulama aynı backend'de yetki kurallarına uyar.
- Üye yalnızca kendisine atanmış içerikleri görebilir.
- Hata, boş ve yükleniyor durumları kullanıcıya anlaşılır biçimde gösterilir; başarısız kayıt başarılıymış gibi sunulmaz.

## 8. Kararlaştırılanlar ve uygulama varsayımları

### Kesinleşen ürün kararları

- Flutter iOS/Android uygulaması ve Flutter Web yönetim/trainer paneli.
- Backend kendi sunucusunda Rust ile çalışacak; PostgreSQL kalıcı veri kaynağı olacak.
- Üye kaydı trainer'ın WhatsApp üzerinden göndereceği davet linkiyle başlayacak.
- Özel ders talepleri, iptal ve değişiklikler trainer onayına gider; uygulama içi ve push bildirimleri kullanılır.
- Trainer ölçüm kayıtlarını düzenleyebilir. Başlangıç ölçüm alanları kg, cm ve % birimlerini kullanır.
- Üye alerji/beslenme notlarını düzenleyebilir, diyet geçmişini görebilir, öğünleri tamamlandı işaretleyebilir.
- Üye egzersizi tamamlandı işaretleyebilir ve gerçekleşen set/tekrarları kaydedebilir.
- Fotoğraf/video ilk sürüm kapsamındadır; saklama ve manuel silme politikası ürün sahibi tarafından yönetilir.
- Koyu tema ve panelden değiştirilebilir tema ayarları ilk sürüm kapsamındadır.
- Marka adı ve domain daha sonra belirlenir.

### Teknik varsayılanlar (başlangıç önerisi)

- Rust API: Axum; PostgreSQL erişimi ve migration: SQLx.
- Redis başlangıçta kullanılmaz; gerçek ihtiyaç oluşursa cache/queue/rate limit için eklenir.
- Kimlik doğrulama: Firebase Authentication değerlendirilir; API token doğrulamasını yapar, rol ve veri erişimini kendisi uygular. Push için FCM kullanılır. Firebase kullanımı ve veri konumu canlıya çıkmadan önce doğrulanır.
- WhatsApp daveti: backend tarafından üretilen tek kullanımlık, süresi dolan link; uygulamanın paylaşım menüsünden WhatsApp'a manuel gönderim. Bu yöntem WhatsApp otomasyon API'si gerektirmez; otomatik WhatsApp mesajı ücretsiz varsayılmaz.
- Yerel veritabanı: SQLite/Drift önerilir; çevrimdışı okuma ve eşitleme kuyruğu için. Sunucu PostgreSQL'i tek doğruluk kaynağıdır.
- Face ID/parmak izi cihazdaki oturumu açan yerel kilit olur; biyometrik veri sunucuya gönderilmez. “Beni hatırla” güvenli işletim sistemi depolamasında oturum sürdürür.
- Medya: PostgreSQL dışında özel erişimli S3-uyumlu depolama; self-host için MinIO değerlendirilebilir. Dosya limiti, thumbnail ve video işleme değerleri uygulama öncesi belirlenecek; gzip medya sıkıştırması için kullanılmaz.
- Deployment: self-hosted Docker Compose, HTTPS reverse proxy, secret yönetimi, yedekleme ve geri yükleme testi.
- Platform yöneticisi ayrı roldür; ilk hesap herkese açık kayıtla oluşmaz. Güvenli kurulum ve MFA uygulanır.
- Yedekler sunucuda tutulabilir; sunucu arızasına karşı ikinci, tercihen ayrı lokasyonda şifreli kopya önerilir. Saklama süresini ürün sahibi yönetir ve disk kullanımı izlenir.

### Canlı öncesi netleştirilecekler

- Sunucu, domain, staging/production ayrımı ve yedeklerin ikinci kopyasının konumu.
- Firebase proje ayarları, kullanım/fiyat sınırları ve veri konumu.
- Davet linki geçerlilik süresi ve e-posta/telefon doğrulaması.
- Medya dosyalarının izin verilen türleri ve boyut limitleri.
- Ölçüm alanlarının kesin listesi ve özel ölçüm fotoğraflarına erişim/izin metni.

## 9. Sonraki geliştirici/AI için başlangıç talimatı

Önce bu belgeyi ve projedeki mevcut dosyaları oku. Kesinleşen ürün kararlarıyla ve teknik varsayılanlarla devam et; entegrasyon ispatı bunlarla çelişirse kanıtı ve öneriyi bildir. Backend Rust/self-hosted, PostgreSQL tek doğruluk kaynağıdır; Redis zorunlu değildir. Yetki kontrollerini backend'de uygula, hassas veriyi loglama, medya erişimini koru ve gerçek kullanıcı verisi eklemeden önce erişim testleri yaz. Küçük, test edilebilir adımlarla ilerle; her adımda ilgili analiz/testleri çalıştır ve sonucu bildir.
