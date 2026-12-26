# Ayarlardan önbellek düğmesini kaldırma ve raftan silerken yer açma

- Ayarlar ekranındaki Clear cache satırı, boyut hesaplama ve temizleme olayları kaldırıldı.
- Katalog raflarındaki uzun basma → Remove from shelf işlemi başarıyla tamamlanınca indirilmiş kitap dosyaları ve türetilmiş dosyalar temizleniyor. Favori rafı da bu akışa dahil edildi; tek dokunuşlu kalp düğmesi yalnızca favoriyi kaldırıyor.
- İndirilenler rafı aynı depolama temizleme metodunu kullanıyor.
- Kitap silinirken devam eden indirme iptal edilip durması bekleniyor. İptal, dosya kaydı yüklenmeden ve dosya yeniden adlandırılmadan önce de dikkate alınıyor.
- Kitabın uygulama destek klasörü taranarak kayıtsız/eski formatlar ve yarım indirmeler de siliniyor. PDF dönüşümleri ve CBZ sayfa dosyaları temizleniyor.
- Uzun basma onayı dört dilde, indirilen dosyaların yer açmak için cihazdan silineceğini belirtiyor.

## Doğrulama

- `flutter test test/modules/library/shelf_removal_storage_test.dart test/modules/library/downloaded_tab_test.dart test/modules/profile/settings_cache_removal_test.dart --reporter expanded`: 10 test geçti.
- Testler: dört katalog rafı; üç dosya formatı ve türetilmiş dosyalar; yarım/kayıtsız dosyalar; indirme iptali; sunucu hatasında dosyayı koruma; diğer kitapları ve kişisel dosyaları koruma; ayarlardan düğmenin kaldırılması; indirilenler listesinin güncellenmesi.
- Değişen 12 kaynak/test dosyasında `flutter analyze --no-fatal-infos`: hata veya uyarı yok, 5 bilgi bildirimi (Material import deprecation ve mevcut import sırası).
- Daha geniş kontrol için çalıştırılan mevcut `settings_screen_revenue_cat_test.dart`, test kurulumundaki MaterialLocalizations eksikliği nedeniyle başarısız oldu. Yerelleştirme eklendiğinde de eski paywall beklentileri/zamanlayıcıları başarısız olduğu için bu görev kapsamında değiştirilmedi; ayarlar ekranının istenen davranışı ayrı testte doğrulandı.
- Fiziksel cihaza yeni derleme yüklenmedi.

## Çalışma alanı

- Başlangıçta çok sayıda mevcut değişiklik vardı; korundu.
- AGENTS.md içinde belirtilen üç `.Codex` başlangıç belgesi bu çalışma kopyasında bulunamadı.
