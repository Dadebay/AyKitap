# Offline book import and reader device test

## Input and method

- Inspected `/Users/dadebay/Downloads/Telegram Desktop`: 23 EPUB files, one PDF, plus three non-book files.
- Copied the 24 books to a temporary directory on the connected Samsung SM_A346E, imported each through `OwnBooksStore.addFromPickedFile`, and opened each with the app's actual EPUB or PDF reader screen.
- Tested first-page EPUB navigation using the reader provider and measured both spine entry and displayed page. The four initially flagged files stayed in the same spine section while advancing from page 1 to page 2.
- Tested `Господин прокурор.epub` again in an Android release build, inspected its visible cover on the phone, swiped upward in scroll mode, and confirmed navigation reached the next section. Then the normal reader's next-page action advanced again.

## Result

- All 23 EPUBs and the PDF imported and opened at least once. All EPUBs advanced from their opening page in the tested navigation path. The PDF opened; PDF page turning was not measured in this batch.
- `Kardan Adam'ın Külleri-Isıl Isık.(zm).N.epub` timed out once on a second debug opening after the large batch. It opened and turned a page on the subsequent release run. This intermittent timeout remains unproven as fixed.
- The source of that book already contains garbled heading text in `main.xhtml`; the body text is present and readable.
- `Господин прокурор.epub` has repeated manifest IDs and spine entries in its source archive. It still opened and navigated in these tests. This malformed source may warrant re-export if a customer continues to see failures on another phone.

## Fix and cleanup

- Extended the EPUB full-page SVG sizing fix to covers that use `.cover-svg` and CSS percentage sizes without SVG width/height attributes. The release build displayed the previously blank cover image at 0% on the attached phone.
- Removed temporary imported books and both device staging directories. Verified the three pre-existing own-book files remain. Reinstalled and launched the normal app; removed the temporary smoke-test entrypoint from the repository.
- Rebuilt `build/app/outputs/flutter-apk/app-release.apk` with `lib/main.dart` after the smoke run, so the final release artifact is the normal app.
- Verified `node --check` on the changed JavaScript and `git diff --check`.

The customer's S25 Ultra was not attached; these device results are from the SM_A346E and do not prove the failure cannot recur on the customer's phone.
