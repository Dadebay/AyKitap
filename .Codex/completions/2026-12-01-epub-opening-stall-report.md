# EPUB opening stall report

- The opening percentage is a timed animation, not file/download progress. It reaches 92% after about 3.2 seconds and waits for EPUB readiness. `ReaderProvider` separately fails the opening after 30 seconds if neither success nor failure arrives.
- After 20 additional seconds at 92%, the EPUB reader now offers a one-time report dialog. It is cancelled when the book loads or the reader closes.
- On confirmation, the app sends through the existing `FeedbackApiService.reportProblem` (`POST /problems`) with the book title, IDs, file name/size, device model, OS, Android low-RAM flag, app version/build/mode, and UTC time. It omits the absolute file path and device identifier. No report is sent on dismissal.
- The supplied `Господин прокурор.epub` passed ZIP, XML, manifest-resource and spine-reference checks. This does not establish that the user's phone received identical bytes.
- The attached Samsung has a debuggable 1.1.8+20 build. The reported S25 Ultra screenshot shows Play Store 1.2.1, whose source is not present in this branch, so the exact release-only failure remains undetermined.
- Verification: 7 focused tests passed; targeted analysis had only informational lints; `git diff --check` passed; `flutter build apk --release` produced an APK. The reported S25 Ultra was not available for device testing.
