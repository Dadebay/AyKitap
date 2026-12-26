# Local EPUB opening compatibility investigation and test APK

## Observed scope and limits

- User reports the same book opens from the catalogue but stalls at 92% or renders black after import into Own Books on newer Samsung phones (S25 Ultra/A57). The 2026-12-01 APK also exhibits this.
- Catalogue and imported EPUBs both reach `ReaderScreen`, `EpubSource.fromFile`, and the same base64 transfer into epub.js. There is no separate network EPUB rendering engine or catalogue-only EPUB repair step.
- Catalogue routes use `pushReaderRoute` with the reader entrance/RepaintBoundary. Local EPUB routes (Own Books, offline library, incoming files) previously used MaterialPageRoute.
- No Android device was attached during this turn. Local emulator images were incomplete. The customer's actual failure has not been reproduced or confirmed fixed on S25 Ultra/A57.

## Changes

- Local EPUB routes now use the same reader entrance as the catalogue. Explicitly disabled route snapshotting for the live native reader surface.
- Added bootstrap handling for an already-ready WebView bridge, plus an `onLoadStop` fallback. Both converge on a single guarded load so duplicate readiness notifications cannot reopen the rendition.
- Added explicit checking of JavaScript startup results, main-frame loading errors and Android/iOS renderer termination callbacks.
- Recorded a compact opening stage, Android WebView package/version and coded error in `EpubController`. Stalled-book reports include those details through the existing `/problems` endpoint, with a 500-character cap and no private paths or book text.
- Added a report action to the EPUB error screen with distinct failure wording; it still asks the reader before sending.
- No SDK upgrades, store publication, or device data deletion performed.

The bootstrap test demonstrates the old listener-only code misses an already-dispatched readiness event. This is a deterministic lifecycle test, not proof that this is the customer's root cause. The route difference is another concrete compatibility candidate addressed by these changes.

## Validation and artifact

- `node packages/sakura_epub/test/epub_view_js_test.cjs`: passed, including ready-before-script, ready-after-script and duplicate notification cases.
- Targeted Flutter tests (problem reports, opening Lottie, provider lifecycle): 23 passed.
- Targeted analyzer: no errors or warnings; existing informational deprecated import/directive lints remain.
- `node --check` and `git diff --check`: passed.
- `flutter build apk --release --no-pub -t lib/main.dart`: passed.
- Verified APK package `com.aykitap.aykitap`, version `2.0.0`, build `21`, ZIP integrity, APK v2 signature, and 16 KB ZIP/ARM64 ELF alignment. All seven ARM64 libraries passed the ELF check. This rules out a static alignment defect in this new artifact, not every possible runtime issue.
- Customer test APK: `/Users/dadebay/Downloads/Aykitap-2.0.0-build21-epub-fix-2026-12-02.apk`.
- SHA-256: `af1052c031f48ceb77789d02f4bd5ea0b4827476d25b950df36722c51ddb0b61`.
- Release still uses the project's Android Debug signing key, matching the prior sideload test APK; Play-signed update compatibility is not guaranteed.

Next verification: customer retries the same book through both entry points on the affected phone. If it still fails, the new report identifies whether loading stopped before file reading, during archive opening, or after parsing, and includes the actual WebView version.

Primary references consulted: https://inappwebview.dev/docs/webview/javascript/communication/ ; https://api.flutter.dev/flutter/material/MaterialPage/allowSnapshotting.html ; https://developer.android.com/guide/practices/page-sizes .
