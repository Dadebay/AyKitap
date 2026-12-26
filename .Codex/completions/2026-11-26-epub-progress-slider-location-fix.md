# EPUB ilerleme çubuğu konum düzeltmesi

## Sorun

`Гипотеза любви.epub` içinde alttaki ilerleme çubuğu konum değiştirmiyordu. EPUB konumları XML DOM'dan üretiliyor, fakat bölüm WebView içinde HTML DOM olarak çiziliyordu. Bu kitapta oluşan CFI hedefleri ekrandaki düğümlere uymadığı için `Range` hatası çıkıyor ve sonraki gezinme istekleri kuyrukta kalıyordu.

## Düzeltme

- Konum CFI'leri, bölümün WebView'de kullanılan serileştirilmiş HTML yapısından üretiliyor.
- Eski XML tabanlı konum önbelleği sürümlenerek her kitap için bir kez yenileniyor.
- Geçersiz CFI, gezinme kuyruğunu kilitlemiyor; bölüm başına güvenli dönüş sağlanıyor.
- İlerleme çubuğu testinin Flutter Material sarmalayıcısı düzeltildi.

## Doğrulama

- `node --test packages/sakura_epub/test/epub_view_js_test.cjs`: geçti.
- `flutter test --no-pub --reporter compact test/modules/reader/reader_provider_lifecycle_test.dart test/modules/reader/reader_progress_scrubber_test.dart`: 18 test geçti.
- Samsung SM-A346E cihazında debug APK kuruldu. `Гипотеза любви.epub` çubukla yaklaşık %1 → %51 → %18 konumlarına geçti; kuyruk boş kaldı. Test sonrası ilk okuma konumu `ch1-3.xhtml` içindeki yaklaşık %1 noktasına geri getirildi.
- Dönüştürülmüş `Twenty-Four Hours in the Life of a Woman` EPUB'u açıldı; %62 → %42 → %62 geçişi çalıştı ve önceki konum geri geldi. İlk hızlı kitap değiştirmede bir kez açılış hatası görüldü; ikinci açılışta tekrar etmedi.

Mevcut diğer çalışma ağacı değişikliklerine dokunulmadı.
