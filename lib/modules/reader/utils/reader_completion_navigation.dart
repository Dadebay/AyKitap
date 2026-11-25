import 'package:flutter/material.dart';

import '../../main_nav/main_nav_screen.dart';

/// Leaves the finished reader after its final position has been persisted.
Future<void> leaveFinishedReader(
  BuildContext context, {
  required Future<void> Function() saveProgress,
  required bool openShelf,
  required bool isLocalBook,
}) async {
  await saveProgress();
  if (!context.mounted) return;

  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => MainNavScreen(
        initialIndex: openShelf ? 1 : 2,
        libraryInitialTabIndex: openShelf ? (isLocalBook ? 4 : 1) : 0,
      ),
    ),
    (_) => false,
  );
}
