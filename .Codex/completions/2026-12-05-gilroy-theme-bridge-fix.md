# Restored Gilroy across both Material libraries

- Confirmed Gilroy files and all four registered weights are present in the debug font manifest. VS Code is using the same Flutter SDK as the shell.
- Root cause: `lib/main.dart` imported `package:material_ui/material_ui.dart as legacy`; its supposedly legacy Theme therefore duplicated the material_ui Theme. Screens using `flutter/material.dart` could not see a legacy Theme and fell back to Roboto.
- Restored `package:flutter/material.dart as legacy`, with an explicit compatibility comment and a local deprecation suppression to discourage automatic replacement before the migration is complete.
- Added a regression test that uses the actual AykitapApp theme/builder and checks both Theme systems and the inherited text style in dark/light modes. Before the fix both cases failed with actual Roboto, expected Gilroy. After the fix both passed.
- Combined targeted font/library suite: 8 passed. Analyzer reports informational lints only; `git diff --check` passed.
- Attached to the existing debug app on SM_A346E without replacing the VS Code debugger, performed a hot restart, and observed the Home/Library screens with Gilroy and the new Downloaded label. Detached the extra Flutter connection with the app left running. The user then requested to perform further app testing themselves; no further phone tests were run.
- No font asset removal, app version change or store upload.
