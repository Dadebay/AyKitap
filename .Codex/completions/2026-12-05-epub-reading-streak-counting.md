# EPUB sayfa sayımı, okuma süresi ve streak düzeltmeleri

Tarih: 2026-12-05

## İstek ve sınırlar

EPUB okuma geçmişindeki sayfa/süre tutarsızlıkları ve 28 günlük serinin kaybolması bildirimi incelendi. İki ekran görüntüsündeki kullanıcıların hesaplarına veya backend kayıtlarına erişilmedi. "16 sayfa / 47 dakika" tek başına hatalı bir oranı kanıtlamaz; kodda doğrulanan mekanizmalar aşağıdadır. Kullanıcının talebine göre telefon çalıştırılmadı; kullanıcı cihaz testini kendisi yapacak. Yeni APK, arşiv veya mağaza yayını yapılmadı. Sürüm 2.0.1+23 olarak kaldı.

## Doğrulanan nedenler ve değişiklikler

- EPUB istatistiği tahmini sayfa numarasına bağlıydı. Farklı görünür metin konumları aynı tahmini numarayı paylaşabiliyor; sayım tamamlanana kadar numara 0 olduğunda hiç izlenmiyordu. İstatistik artık görünür başlangıç CFI'sini kullanır. Ekrandaki sayfa tahminine, sayfa geçişlerine ve mevcut tasarıma müdahale edilmedi.
- Görünür sayfa 10 saniye kalınca bir kez sayılır; hızlı tarama bütün geçilen sayfaları okundu saymaz. PDF/CBZ sayısal sayfa kimlikleri korunur; CBZ'nin mevcut 4 saniyelik beklemesi değişmedi. Aynı sayfa/CFI gün içinde yeniden sayılmaz. CFI'ler tercih dosyasında sınırlı uzunlukta SHA-256 kimlikleriyle tutulur. Eşzamanlı ilk tercihler okumasının aynı sayfayı iki kez sayması seri işlemle önlendi.
- Sunucu streak saati kitap yüklenirken başlıyor, ana sayfa hedef saati ilk sayfadan sonra başlıyordu. Tek ölçülen saat iki hizmete aynı saniyeleri gönderir. İlk görünür sayfadan önce geçen yükleme süresi ve hata ekranı sayılmaz. İlk PDF/CBZ sayfası da izlemeye alınır.
- Yinelenen resume çağrısı süreyi sıfırlamaz. Duraklat/devam sırasında saniye altındaki kalan süre korunur. Save/close ve dispose aynı süreyi iki kez göndermez. Inactive/hidden/paused/detached durumunda üç okuyucuda da saat durur.
- Kapatılırken devam eden sayfa yazımı süre raporundan önce tamamlanır; son sayfa sonraki oturuma sarkmaz. Sayfa yazım hatası sonraki süre raporlarını bloke etmez.
- Yerel günlük hedef ve sayfa tekrar kontrolü sunucunun Aşkabat gün sınırına (UTC+05:00) hizalandı. Hedef 900 saniye olarak kaldı. Önceki sürümün sıfırsız tarih biçiminde tuttuğu bugünkü hedef süresi korunur.
- Başlangıç özeti henüz yokken başarılı rapor tamamen yok sayılıyordu. Raporun doğrulanmış today/current_streak/best_streak değerleri artık uygulanır. Sonraki ekran açılışında tam özet tekrar alınır; henüz alınmamış geçmiş ay verileri uydurulmaz.
- Rapor sonucu gün/hafta yanında aylık toplamları ve yüklenen geçmişi günceller. Tarihçe günü yinelenmez. Hafta/ay değişiminde doğru takvim aralığı kullanılır. Aylık dakikanın yetkili toplamı ekran açılırken GET /streaks/me'den alınır.
- Rapor öncesinde başlamış GET özeti/geçmişi, daha yeni doğrulanmış raporu geri alamaz. Aynı anda gelen özet yenilemeleri tek istek paylaşır. Streak ekranı her açıldığında özet yenilenir; geçmiş başarısız istekte boşaltılmaz.
- Seri sayısı ve goal_met sunucudan gelir; geçmişteki en yüksek değeri zorla tutarak gerçek bir seri kesilmesi gizlenmez. Not ekleme/konum koruma ve kutlama overlay düzeltmeleri korundu.

## Doğrulama

- İlk odaklı test grubu: 35 başarılı (yeni saat, sayfa tekrar kontrolü, Aşkabat gün sınırı, eski hedef verisi geçişi, streak rapor yarışları; mevcut seri/kutlama ve EPUB yaşam döngüsü testleri).
- Yakın okuyucu regresyon grubu: 25 başarılı (EPUB progress notifier, gerçek 10 saniyelik sayfa beklemesi, konum geri yükleme/snapshot ve PDF yaşam döngüsü testleri).
- Toplam: 60 başarılı test.
- Değişen hizmetler, yardımcılar, okuyucu giriş noktaları, streak ekranı ve yeni testlerde analiz çalıştırıldı. Derleme hatası/uyarı yok; mevcut legacy Material import ve import sıralaması bilgi mesajları var. Yeni eklenen testin import sıralaması düzeltildi.
- Testler sahte ağ adaptörü kullanır; kullanıcıların canlı okuma/streak kayıtlarına yazılmadı. Home-screen widget eklentisinin test ortamında bulunmaması logları uygulamada doğrulanmış bir hata değildir.
- Loglar: /tmp/aykitap_streak_final_tests.log, /tmp/aykitap_streak_reader_regression_tests.log, /tmp/aykitap_streak_final_analyze.log.

## Backend tarafında kalan konu: geçmiş günler ve kaybolan 28 gün

Mevcut lib/core/network/streak_endpoints.dart sözleşmesi, POST /streaks/report verisini sunucuya ULAŞTIĞI Aşkabat gününe yazar; geçmiş güne kayıt kabul etmez. Uygulama çevrimdışı süreyi diskte saklar ve bağlantı dönünce gönderir. Bağlantı ertesi gün gelirse önceki günün serisini bu API ile doğru güne işlemek mümkün değildir. Bu değişiklik geçmişte kaybolmuş 28 günü geri yüklemez.

Backend geliştirme/kontrolü gerekir:

1. Etkilenen hesabın /streaks/me ve /streaks/history verileri, günlük saniyeler ve rapor alım zamanları incelenmeli. 28 günün neden kaybolduğu hesap verisi olmadan kesinleştirilemez.
2. Tarih/saat aralığı ve benzersiz olay kimliğiyle güvenli geçmiş gün raporlaması desteklenmeli. Sonrasında istemci kuyruklarını günlere ayırarak bu sözleşmeye geçirmek gerekir; mevcut API'ye desteklenmeyen date alanı eklenmedi.
3. Yanıtı kaybolmuş başarılı bir POST tekrar gönderildiğinde iki kez sayılmaması için sunucuda idempotency desteği gerekir; mevcut sözleşme bunu tanımlamıyor.
4. Seri hesabı kontrolü: dün 900 saniye tamamlanmışsa bugün henüz 900 saniye dolmadı diye devam eden seri erken sıfırlanmamalı. Streak gününün sayfa adedine bağlı olmaması ve backend günlük hedefinin 15 dakika olması doğrulanmalı. Bunlar backend için kontrol maddeleridir; mevcut hesapta neden oldukları kanıtlanmadı.
5. Geçerli önceki günler doğrulandıktan sonra etkilenen hesapların geçmiş/seri düzeltmesi backend/admin üzerinden yapılmalı. Ödül veya bakiye istemcide değiştirilmedi.
