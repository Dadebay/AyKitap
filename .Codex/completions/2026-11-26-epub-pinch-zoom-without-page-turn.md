# EPUB pinch zoom without page turn

Date: 2026-11-26

## Cause

The EPUB WebView disabled native zoom. The reader's two-finger callback instead changed font size after release, which repaginated the book. The JavaScript swipe detector also called `preventDefault()` during multi-touch, preventing the browser from magnifying the current page.

## Changes

- Enabled native WebView pinch zoom with no zoom buttons.
- Left two-finger motion to the WebView while retaining the swipe detector's multi-touch page-turn guard.
- Removed the app's font-size change on pinch. The font-size setting remains available through reader settings.

## Verification

- `node --check packages/sakura_epub/lib/assets/webpage/html/epubView.js`: passed.
- `node packages/sakura_epub/test/epub_view_js_test.cjs`: passed.
- `flutter test --no-pub test/modules/reader/reader_pinch_scale_tracker_test.dart`: 3 passed.
- `flutter build apk --debug --no-pub`: passed and installed on Samsung SM-A346E.
- Opened the imported Anna EPUB on device. A simulated two-finger pinch increased `visualViewport.scale` from 1.0 to 1.8 while CFI and computed font size stayed unchanged. A reverse pinch reduced scale to approximately 1.0 with the same CFI. Volume-up and vertical swipe page navigation worked afterward.
