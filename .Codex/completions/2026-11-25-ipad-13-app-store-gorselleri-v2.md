# 13 inç iPad App Store görselleri, ikinci tasarım

- İstek: İlk beş ekran görüntüsünü daha güçlü bir görsel sunuma dönüştürmek; görsel üretimine izin verildi.
- Çıktı: `docs/store-assets/ipad-13-2026-11-25-v2/` içinde beş PNG ve sadece bu beş dosyayı içeren ZIP.
- Boyut: Her PNG 2064 × 2752 piksel; dosyalar birbirinden farklı ve ZIP doğrulandı.
- Yöntem: Built-in `image_gen` ile üç saydam 3D kitap illüstrasyonu üretildi. Üretim istemleri sırasıyla (1) turuncu ve mor ışıklı açık kitap, (2) aynı stilde üç kitaplık yığın ve kurdele, (3) turuncu ayraçlı yelpaze biçimli kitap sayfaları idi. Gerçek iPad simülatör ekran görüntüleri değiştirilmeden bir tasarım düzeninin içine yerleştirildi.
- Yeniden üretim: `python3 docs/store-assets/ipad-13-2026-11-25-v2/build_store_images.py`.
- Kontrol: Beş görsel tek tek incelendi; görünür başlıklar ve uygulama ekranları kontrol edildi. Uygulama kaynak kodunda değişiklik yapılmadı.
