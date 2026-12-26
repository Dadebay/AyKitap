# Android ana ekranda iki Aýkitap simgesi

## Bulgular

- Paylaşılan ekran görüntüsündeki üst simge ilk Android launcher ikonuyla, Dock'taki simge ise 15 Kasım 2026'da eklenen yılbaşı ikonuyla eşleşiyor.
- Android uygulamasının kimliği `com.aykitap.aykitap`; manifestte tek `MAIN`/`LAUNCHER` etkinliği bulunuyor.
- Bağlı Samsung cihazda bu kimlikle yalnızca bir Aýkitap paketi kurulu. Görülen `com.googadev.elkitap` ayrı, farklı ikonlu bir uygulama.

## Sonuç

Ekran görüntüsündeki en olası neden ana ekranda eski ikonla kalmış bir kısayol ve Dock'a eklenmiş yeni ikonlu kısayol. Görüntü tek başına her iki kısayolun aynı pakete açıldığını kesin olarak kanıtlamaz. Kullanıcı iki simgeyi açıp aynı hesap ve okuma ilerlemesini gördüğünde eski kısayolu yalnızca ana ekrandan kaldırabilir; uygulamayı silmesine gerek yoktur.

Kod değişikliği yapılmadı.
