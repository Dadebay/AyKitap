# Yerel okuyucu ve kitap önerisi düzeltmeleri

## Değişiklikler

- Yerel EPUB, PDF ve CBZ kitaplarının okuma ilerlemesi yalnızca cihazda kaydediliyor. Sunucuya ilerleme bildirimi ve katalog erişim kontrolü için yalnızca gerçek katalog kitap kimliği kullanılıyor.
- EPUB bölüm geçişi, içindekilerde yer almayan kapak ve ön sayfalardan sonraki bölümü omurga sırasıyla buluyor.
- Kitabın son sayfasında görünen `NextBookOffer` önerisi EPUB, PDF ve CBZ okuyucularından kaldırıldı.

## Doğrulama

- `flutter test test/modules/reader/reader_next_chapter_test.dart test/modules/reader/reader_local_progress_test.dart`: 6 test geçti.
- `flutter analyze --no-fatal-infos` ilgili okuyucu dosyalarında başarılı; yalnızca mevcut bilgi düzeyindeki uyarılar var.
- `node --check packages/sakura_epub/lib/assets/webpage/html/epubView.js` başarılı.
- Android SM A346E için debug APK derlendi ve yüklendi. Yerel EPUB kapaktan Prolog'a “İndiki bap” ile geçti; açılışta kitap ilerlemesine yönelik GET/POST isteği görünmedi.
- Test için eklenen EPUB kopyası kitaplıktan ve cihazın İndirilenler klasöründen kaldırıldı.

## Not

`AGENTS.md` içinde istenen `.Codex/COMMON_MISTAKES.md`, `.Codex/QUICK_START.md` ve `.Codex/ARCHITECTURE_MAP.md` dosyaları depoda bulunamadı.
