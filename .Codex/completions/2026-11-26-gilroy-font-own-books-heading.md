# Gilroy font and own books heading

- Restored `package:flutter/material.dart` as the `legacy` import in `lib/main.dart`. The Flutter Material screens now receive the intended Gilroy theme; the accidental `material_ui` alias left them using the default theme in fresh debug builds.
- Removed the redundant `Goşulan kitaplar` heading from the own books tab. The shelf now starts directly under the tab bar, like the other library tabs.
- Verified `flutter build apk --debug --no-pub` succeeds, the Gilroy font assets are packaged in the APK, installed the debug APK on the connected Android phone, and observed Gilroy on launch.
- `git diff --check` passes. Targeted `flutter analyze` reports only existing info-level migration and import-order diagnostics.
