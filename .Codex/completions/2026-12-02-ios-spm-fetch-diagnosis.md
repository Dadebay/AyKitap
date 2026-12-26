# iOS Swift Package Manager fetch diagnosis

- The `xcodebuild -resolvePackageDependencies` process was active for over 12 minutes and had Git clones for Firebase iOS SDK and SwiftyGif in progress.
- Both temporary Git pack files grew during a six-second sample (Firebase ~103 MB to ~108 MB; SwiftyGif ~123 MB to ~126 MB). HTTPS access to both GitHub repositories returned HTTP 200. This is slow package downloading, not a frozen build.
- `Package.resolved` currently pins 26 Swift packages; several pins differ from the committed version, including Firebase, OneSignal, and RevenueCat. The first resolution of these versions can fetch substantial repository history.
- No active `flutter run` process was present; only the Flutter daemon and an orphaned `xcodebuild` resolver remained. When dependency resolution completes, the user needs to start the iPhone run again in VS Code.
- Disk had ~366 GiB available. No project code or package cache was changed during this diagnosis.
