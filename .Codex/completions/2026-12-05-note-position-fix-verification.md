# Confirmed existing note-position fix

- Reviewed the user's support screenshot describing a jump to earlier EPUB pages after adding a note/mark in "Мужчины с Марса, женщины с Венеры".
- Confirmed `reader_view_notes.dart` captures the current page CFI before opening the note sheet and restores it if the position drifted, including cancellation/save-failure paths.
- Confirmed the EPUB reader keeps `resizeToAvoidBottomInset: false` so the note keyboard does not shrink and repaginate the reading viewport. PDF/CBZ readers retain the same keyboard-resize protection.
- This code was present in the 2.0.1 (22) build uploaded in the preceding task. Current pubspec and generated iOS version metadata still report 2.0.1/22.
- Read-only code verification; no new application changes or device/book-specific runtime retest performed.
