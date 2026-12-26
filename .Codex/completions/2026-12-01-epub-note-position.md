# EPUB note position

- In `lib/modules/reader/views/reader_view_notes.dart`, keep the text selection until the note sheet closes and capture the current page CFI before opening it.
- After save, cancel, or save failure, wait briefly for the keyboard and route animation to settle; if the EPUB moved, restore the captured page CFI.
- Verified targeted Flutter analysis has no issues, debug APK builds successfully, and `git diff --check` passes.
- Reproduced the page movement on the connected Android phone during investigation. The final position restore guard was built but its device acceptance check was left to the user on request.
- Removed the four temporary local notes created during diagnosis; three pre-existing notes remain.
