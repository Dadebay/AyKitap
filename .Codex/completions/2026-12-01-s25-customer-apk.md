# S25 Ultra customer test APK

- Built the current app with `flutter build apk --release -t lib/main.dart`.
- Copied the resulting universal APK to `/Users/dadebay/Downloads/Aykitap-2.0.0-build21-S25-test.apk` (106 MiB).
- Verified Android package `com.aykitap.aykitap`, version name `2.0.0`, version code `21`, APK ZIP integrity, APK v2 signature, and matching SHA-256 hashes between build output and the copied file.
- SHA-256: `439e04c9c2d21c93de0678cbe89cec45dece5c1f1b8cae0fd5b2905041da9584`.
- The Gradle release build is currently configured with `signingConfigs.debug`; the APK certificate is `CN=Android Debug`. It cannot update a Play-installed copy signed with a different certificate. A Play Console internal test release is the appropriate way to update that customer's installed app without removing its data.
- Did not change application code or publish a store release for this build.
