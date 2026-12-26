# Reader bitirme kartı kaldırıldı

- EPUB, PDF ve CBZ okuyucularındaki son sayfada açılan tebrik kartı kaldırıldı.
- Kartın widget'ı, çıkış yönlendirme yardımcısı, metinleri ve artık kullanılmayan son sayfa durumu silindi.
- Okuma ilerlemesini kaydetme, normal geri dönüş ve kitaplık tamamlama kayıtları korunuyor.
- `flutter test --no-pub` ile ilerleme snapshot, notifier ve provider yaşam döngüsü testleri: 28 test geçti.
- Hedefli `flutter analyze --no-pub --no-fatal-infos`: hata yok; mevcut bilgi düzeyindeki import/sıralama uyarıları var.
- Fiziksel cihazda bu değişiklik için yeniden kurulum yapılmadı.
