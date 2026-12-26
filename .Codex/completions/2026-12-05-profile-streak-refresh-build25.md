# Profile streak refresh and release APK 2.0.3 (25)

Date: 2026-12-05

## Observed issue and verified cause

The user's screenshots show best streak 1 / only Tuesday completed on the profile card, then best streak 3 / Tuesday–Thursday completed after opening the Streak page. Current streak remains 0 in both screenshots; this task does not reinterpret that server-provided value.

ProfileScreen called StreakService.load(), which is a no-op after an overview has loaded. StreakScreen calls load(forceRefresh: true). MainNavScreen keeps visited tab States mounted, so returning to Profile did not even rerun initState. This explains the different freshness of the two views without establishing a backend calculation error.

## Fix

- Profile requests a fresh shared overview when first visible, when a kept-alive profile tab becomes active again, and when the app resumes with that tab active.
- MainNav passes the profile's active state and only reconfigures its cached ProfileScreen widget on tab switches. The existing screen State, layout, navigation animation and scroll state are retained; heavy pages are not reconstructed on every animation frame.
- Profile removes its lifecycle observer on dispose. An inactive profile does not issue refresh requests on app resume.
- Existing StreakService single-flight and stale-response protections remain in use. No local reconstruction of current/best streak or reward changes were introduced.
- Added the already-locked connectivity_plus_platform_interface 2.1.0 as a direct dev dependency for the test fake. Its version did not change; no runtime plugin upgrade was made.

## Verification

- Three new ProfileScreen widget regressions passed: initial stale best/week refresh without opening Streak; returning to the same mounted State; foreground refresh only for the active tab and observer disposal.
- Nearest regression suite (profile refresh, streak reports/state, Gilroy fonts, profile card layouts): 23 tests passed.
- Analyzer: no errors or warnings; only two existing legacy Material deprecation info messages in Profile/MainNav.
- git diff --check passed for edited tracked files.
- In-app book/streak testing on the phone is left to the user.

Logs:
- /tmp/aykitap_profile_streak_refresh_tests.log
- /tmp/aykitap_profile_streak_regression_tests.log
- /tmp/aykitap_profile_streak_analyze.log

## Release and installation

- Version/build advanced from 2.0.2+24 to 2.0.3+25; Flutter/Android and Runner/widget version metadata synchronized. Independent iOS test-target versions were preserved.
- flutter build apk --release --build-name=2.0.3 --build-number=25 succeeded (assembleRelease 68.6 seconds).
- APK: /Users/dadebay/Downloads/Aykitap-2.0.3-build25-release.apk
- Size: 106.2 MiB / approximately 111.3 MB.
- SHA-256: e386e3a4f10d13c7525bf22bf3dc159ca2257ca88ec2f5fdc9ff626c9f1427e9
- Verified APK package/version, non-debuggable release mode, AOT libraries for all three configured ABIs, ZIP integrity, signature v2 and 16 KB ZIP alignment.
- Bundled Gilroy font weights 400/500/600/700 match the source files. EPUB JavaScript matches the current source.
- Existing test/sideload signing configuration was retained. No store upload was made.
- Installed with adb install -r on connected Samsung A34 (SM-A346E, Android 16, RFCW504Z11B): Success. No uninstall or data clear.
- Confirmed installed versionName 2.0.3 / versionCode 25 and absence of DEBUGGABLE flag; launched MainActivity for the user's manual test.
- Previous 2.0.2 (24) APK in Downloads was retained.

Build log: /tmp/aykitap_release_2.0.3_build25.log
