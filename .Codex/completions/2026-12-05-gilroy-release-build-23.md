# Gilroy theme ownership and clean release build 23

## Evidence

- The old release APK in `build/app/outputs/flutter-apk/` was dated 2026-12-02 15:27 Asia/Ashgabat, before the latest theme import correction. It already contained all Gilroy files, so missing font assets was not established as the cause of the earlier theme fallback.
- Legacy Flutter Material and material_ui use different Theme types. The earlier wrong `legacy` alias resolved both themes to material_ui; the preceding regression test reproduced Roboto instead of Gilroy on legacy screens.
- Font files have valid loadable data. A real-font test loads all four assets through FontLoader and checks their glyph measurements differ from test/system fallback. Read-only cmap inspection confirmed the sampled Turkmen and Russian interface characters are present in all four files.

## Changes

- Moved ownership of both Material themes, Gilroy family, app-bar settings and lightweight page transitions into `lib/core/theme/app_material_theme.dart`. The intentional legacy import has a scoped deprecation suppression and an explicit compatibility warning. Main no longer holds a fragile legacy alias or duplicated font/theme definitions.
- Registered material_ui 1.11.0 as an explicit direct app dependency. This is the already-resolved version; no package version upgrade occurred (`pubspec.lock` only changed its direct/transitive classification).
- Added explicit project-root working directory and `lib/main.dart` entrypoints to the three application VS Code launch configurations.
- Kept version 2.0.1 and increased build to 23 in Flutter and iOS Runner/widget settings so the new release can be identified and uploaded after build 22.

## Validation and delivery

- Expanded the root-theme tests to cover dark/light themes, primary/body/inherited text, and navigation through both legacy and material_ui page routes.
- Combined targeted font and library suite: 9 passed. The font/theme/main analyzer run reports no issues. `git diff --check` and Xcode project plist validation passed.
- Completed `flutter clean`, `flutter pub get`, and `flutter build apk --release --no-pub -t lib/main.dart` with Flutter 3.50.1.
- Verified release APK manifest reports versionName 2.0.1 / versionCode 23; all four Gilroy asset hashes match source files, weights 400/500/600/700 and the GilroyRegular alias are registered, the AOT binary retains the Gilroy family reference, APK ZIP integrity and signing passed, and 16 KB ZIP alignment passed.
- Artifact: `/Users/dadebay/Downloads/Aykitap-2.0.1-build23-Gilroy-fix.apk`. Copied file checksum matches the build output.
- No phone execution or manual device testing in this turn, following the user's request to handle app testing themselves. No store upload was performed. iOS build metadata is ready at 2.0.1 (23), but a new iOS archive was not built in this task.

Logs: `/tmp/aykitap_gilroy_final_tests.log`, `/tmp/aykitap_gilroy_final_analyze.log`, `/tmp/aykitap_gilroy_release_build.log`.

Primary documentation consulted: https://docs.flutter.dev/cookbook/design/fonts ; https://api.flutter.dev/flutter/painting/TextStyle/fontFamily.html .
