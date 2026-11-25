# Anna Karenina EPUB ilerleme çubuğu

## Sorun

Anna Karenina EPUB'unda (kitap 1261) ilerleme çubuğu yaklaşık %50'ye çekildiğinde içerik ilk sayfada kalıyordu. Ekli logda ilk sayfanın tahmini toplamı 917, 1102 ve 1125 olarak artıyordu; konum listesi hâlâ oluşturuluyordu. Bu EPUB 399 spine öğesi içeriyor. epub.js `generate()` tamamlanana kadar `total` değerini sıfır bırakıyor. Önceki `toProgress()` yalnızca listenin boş olup olmadığını kontrol ettiğinden, kısmi listeyle %50 isteği ilk CFI'ye dönüyordu. EPUB içindeki fontlara ait OTS uyarıları ayrı bir içerik sorunu; arama/konum hatasının nedeni değil.

## Düzeltme

- `epubView.js` içinde konum listesinin tamamen hazır olduğunu izleyen durum eklendi.
- Erken gelen yüzde aramaları saklanıp tam liste ve başlangıç konumu hazır olduğunda son istenen yüzdeye gidiliyor.
- Kısmi listeye dayalı geçici toplam sayfa sayısı gösterilmiyor.
- Çok bölümlü EPUB'lar için konum taramasındaki bölüm başı bekleme 100 ms'den 10 ms'ye indirildi.

## Kontrol

- `node --check packages/sakura_epub/lib/assets/webpage/html/epubView.js` başarılı.
- `git diff --check` başarılı.
- `flutter build apk --debug` başarılı ve APK bağlı Samsung SM-A346E cihaza `adb install -r` ile yüklendi.
- Cihazda aynı Anna Karenina kitabı açılıp çubuk ortaya sürüklendi: içerik XXIX bölümüne geçti, gösterge %51 oldu. Çubuk başlangıca geri götürüldü ve kapak sayfası ile %0 yeniden görüldü.
