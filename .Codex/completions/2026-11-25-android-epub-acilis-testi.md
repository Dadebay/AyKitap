# Android EPUB açılış testi

- Test dosyası: `/Users/dadebay/Downloads/Telegram Desktop/rebekka_yarros-oniksovij_shtorm-68d692908c43a.epub`
- Cihaz: Samsung SM A346E, Android 16 (API 36), USB bağlantısı.
- `flutter run -d RFCW504Z11B` ile güncel yerel debug sürümü yüklendi.
- EPUB, Android'in İndirilenler klasörüne kopyalandı ve uygulamada **Öz Kitaplarym** üzerinden içe aktarıldı.
- Kapak açıldı; içindekilerden **Глава 1** seçildi, sonraki sayfayla **Глава 2** açıldı. Okuyucu kapatılıp yeniden açıldığında **Глава 2** konumu geri yüklendi.
- Bu Android cihazda %92'de takılma tekrar oluşmadı. %92, `book_opening_overlay.dart` içindeki zamanlı animasyonun `loaded` sinyalini beklerken durduğu üst sınır; gerçek dosya yükleme yüzdesi değil.
- EPUB ZIP bütünlük ve XML denetimleri geçti. Günlüklerde gömülü fontlar için `OTS parsing error: post: Bad number of glyphs` uyarısı görüldü; bölüm metni görüntülendi. İçe aktarılan kitabın katalog API'sinde bulunmamasından kaynaklanan 404/500 istekleri de görüldü; açılışı engellemedi.
- Kod değiştirilmedi. iOS'taki bildirilen takılma Android testinde doğrulanamadı; iOS'a özgü veya kurulu sürüme/yerel okuma verisine bağlı olabilir.
