# Converted EPUB opening fix

Date: 2026-11-26

## Cause

Some converted EPUBs store XHTML documents with a `.html` extension. The bundled EPUB parser treated those documents as HTML. A self-closing `<script/>` in the tested *Twenty-Four Hours in the Life of a Woman* EPUB then consumed the following body markup, leaving the reader blank. The failed parse also left an empty saved location list, so later opens could show incorrect progress.

## Changes

- Parse `.html`/`.htm` spine documents with the XHTML namespace as XHTML, with the previous HTML parser as fallback for invalid XML. Other HTML documents keep their existing behavior.
- Regenerate cached locations when the saved list is empty.
- Recompute the current reading percentage from generated locations when resending an earlier relocation.

## Verification

- `node --check` on both changed JavaScript files: passed.
- `node packages/sakura_epub/test/epub_view_js_test.cjs`: passed.
- `git diff --check`: passed.
- `flutter build apk --debug --no-pub`: passed.
- Installed the APK on connected Samsung SM-A346E (Android device `RFCW504Z11B`). Imported and opened the supplied Anna, Frank Herbert, and Stefan Zweig EPUBs through Own Books.
- The Stefan Zweig EPUB showed its title page, rebuilt 87 locations after a previously empty cache, displayed 0% at the start, and advanced to readable body text using the volume-up page action.
- Removed the three temporary test imports and copied test files from the device after verification. Existing local books remained.

## Note

The sample files were found in the local Telegram Desktop downloads directory. No backend or admin-panel changes were needed.
