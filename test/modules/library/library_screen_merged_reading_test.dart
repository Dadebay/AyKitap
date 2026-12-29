import 'package:aykitap/core/localization/strings/library_strings.dart';
import 'package:aykitap/modules/library/library_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Downloaded has a separate shelf next to Reading', () {
    expect(LibraryScreen.tabCount, 6);
    expect(LibraryScreen.tabLabels, [
      LibraryStrings.tabReading,
      LibraryStrings.tabDownloaded,
      LibraryStrings.tabFinished,
      LibraryStrings.tabPurchased,
      LibraryStrings.tabFavorites,
      LibraryStrings.tabOwnBooks,
    ]);
    expect(LibraryScreen.readingOpensLocalFilesWhenOffline, isTrue);
    expect(const LibraryScreen().initialTabIndex, 0);
    expect(const LibraryScreen(initialTabIndex: 1).initialTabIndex, 1);
    expect(() => LibraryScreen(initialTabIndex: 6), throwsAssertionError);
  });
}
