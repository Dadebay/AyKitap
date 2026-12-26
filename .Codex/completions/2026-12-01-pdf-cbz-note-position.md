# PDF and CBZ note position

- Reviewed the shared page-note sheet and both reader layouts. The note text field opens the keyboard while the reader remains mounted; the default `Scaffold` keyboard resize could change the PDF/CBZ page viewport and move the visible position.
- Set `resizeToAvoidBottomInset: false` on both reader Scaffolds, matching the EPUB reader. The modal note sheet still handles its own keyboard inset.
- Verification: targeted `flutter analyze` found no errors or warnings in the changed reader files; `git diff --check` passed. No device interaction was performed; the user will test the reading position in their books.
