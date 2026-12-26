# iOS 2.0.1 (22) archive and App Store Connect upload

## Result

- Resolved the reported CocoaPods sandbox mismatch with `pod install`. `ios/Podfile.lock` now matches `ios/Pods/Manifest.lock`; no tracked Podfile or lockfile change was required.
- Ran `flutter build ipa --release --no-pub -t lib/main.dart --export-method app-store` successfully.
- Verified the signed archive and exported IPA use bundle ID `com.aykitap.aykitap`, version `2.0.1`, build `22`. The home widget extension also reports `2.0.1` / `22`.
- `codesign --verify --deep --strict` passed on the archived app.
- Copied the archive into Xcode Organizer's permanent archive directory.
- Uploaded that archive through `xcodebuild -exportArchive`, destination `upload`, method `app-store-connect`, automatic signing, team `V793RH49BX`, and `manageAppVersionAndBuildNumber=false`.
- At 2026-12-03 11:36:43 Asia/Ashgabat, Xcode reported `Uploaded package is processing`, `Upload succeeded`, `Uploaded Runner`, and `** EXPORT SUCCEEDED **`. The command exited successfully. This confirms upload acceptance; no App Review submission was performed or requested.

## Artifacts

- Organizer archive: `/Users/dadebay/Library/Developer/Xcode/Archives/2026-12-03/Aykitap 2.0.1 (22).xcarchive`.
- IPA: `/Users/dadebay/Downloads/Aykitap-2.0.1-build22-iOS.ipa`.
- Export output and summary: `build/ios/ipa/`.
- Local IPA SHA-256: `519ce5bd0da90a159969a353f850ddcf2068e9e2654e53ad2e119ed39f5f18e7`; copied IPA checksum matches.
- Build log: `/tmp/aykitap_ios_archive_201_22.log`.
- Upload receipt log: `/tmp/aykitap_appstore_upload_201_22.log`.

## Non-blocking warnings

- Flutter flags a default launch-image placeholder in the asset catalog.
- Apple accepted the app upload but reported missing SDK dSYMs for FirebaseAnalytics, GoogleAdsOnDeviceConversion, GoogleAppMeasurement, GoogleAppMeasurementIdentitySupport and PDFium. Symbolication of crashes inside those binary SDKs can be limited. The app archive's own signing validation passed.
- `flutter_secure_storage` still uses CocoaPods because its current installed plugin has no Swift Package Manager support.

No product source changes were needed for this archive/upload task. Existing uncommitted changes were preserved. `git diff --check` passed.
