# iOS ve Android sürüm eşitleme

## İstek

Yeni yayın için iki platformun sürümünü eşitlemek. Kullanıcının Google Play ekran görüntüsünde son üretim sürümü 1.1.7 (17). Yerel proje 1.1.7+19 idi.

## Yapılan değişiklik

- `pubspec.yaml`: `1.1.8+20`.
- `ios/Runner.xcodeproj/project.pbxproj`: Runner'ın Debug, Release ve Profile yapılandırmalarında `FLUTTER_BUILD_NAME` ve `MARKETING_VERSION` 1.1.8; `FLUTTER_BUILD_NUMBER` ve `CURRENT_PROJECT_VERSION` 20.
- Android `versionName` ve `versionCode` değerleri Flutter sürümünden türetiliyor; ayrı sabit değer yok.

## Kontrol

- `flutter build apk --debug` başarılı. APK paket bilgisinde `versionName='1.1.8'`, `versionCode='20'` doğrulandı.
- iOS proje ve `Info.plist` için `plutil -lint` başarılı; `Info.plist` Flutter sürüm değişkenlerini kullanıyor.
- `git diff --check` başarılı.
- `xcodebuild -showBuildSettings` Swift paket çözümlemesinde uzun süre beklediğinden durduruldu; iOS derlemesi çalıştırılmadı.
