// A crash, an unfinished page count or a quick exit must never cost the reader
// their place in the book.
import 'dart:async';

import 'package:aykitap/core/models/library_book.dart';
import 'package:aykitap/core/services/last_read_book_store.dart';
import 'package:aykitap/core/services/streak_service.dart';
import 'package:aykitap/modules/reader/provider/reader_provider.dart';
import 'package:aykitap/modules/reader/utils/cbz_extraction.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakura_epub/sakura_epub.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_dio_adapter.dart';

EpubLocation _at(double progress, String cfi, {int page = 0, int total = 0}) =>
    EpubLocation(
      startCfi: cfi,
      endCfi: cfi,
      href: 'ch1.xhtml',
      tocHref: 'ch1.xhtml',
      progress: progress,
      page: page,
      totalPages: total,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const cfi = 'epubcfi(/6/14!/4/2/10)';

  setUp(() {
    SharedPreferences.setMockInitialValues(
        {'book_7_cfi': cfi, 'book_7_progress': 0.42, 'book_7_page': 96});
    StreakService.instance.resetForTest();
    FakeDioAdapter.install();
  });

  Future<ReaderProvider> open() async {
    final provider = ReaderProvider();
    addTearDown(provider.dispose);
    await provider.initialize(bookId: 7, bookTitle: 'Test');
    return provider;
  }

  // There is no WebView here, so the appearance calls at the end throw.
  void loaded(ReaderProvider provider) {
    runZonedGuarded(provider.onEpubLoaded, (_, __) {});
    expect(provider.isLoading, isFalse);
  }

  test('a renderer crash mid-book reopens it, then gives up after two',
      () async {
    final provider = await open();
    for (var crash = 0; crash < 2; crash++) {
      final attempt = provider.openAttempt;
      loaded(provider);
      provider.onEpubCrashed();
      await pumpEventQueue();
      expect(provider.loadFailed, isFalse);
      expect(provider.openAttempt, greaterThan(attempt));
      expect(provider.savedCfi, cfi);
    }
    loaded(provider);
    provider.onEpubCrashed();
    expect(provider.loadFailed, isTrue);

    await provider.reopen();
    expect(provider.loadFailed, isFalse, reason: 'the button still works');
  });

  test('progress is not saved as 0% while the book is still being counted',
      () async {
    final provider = await open();
    loaded(provider);
    provider.cancelPositionRestore();
    provider.onRelocated(_at(0, cfi));
    await provider.saveAndClose();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('book_7_progress'), 0.42);
    expect(prefs.getString('book_7_cfi'), cfi);
  });

  test('leaving before the book has opened keeps the saved place', () async {
    final provider = ReaderProvider();
    addTearDown(provider.dispose);
    final opening = provider.initialize(bookId: 7, bookTitle: 'Test');
    await provider.saveAndClose();
    await opening;
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('book_7_progress'), 0.42);
    expect(prefs.getInt('book_7_page'), 96);
    expect(provider.isInitialized, isFalse);
  });

  test('the last EPUB page reaches the widget as "300 of 300", not 301',
      () async {
    await LastReadBookStore.instance.recordOpened(
        book: const LibraryBook(id: 7, name: 'Test'), path: 'a', format: 'epub');
    final provider = await open();
    loaded(provider);
    provider.cancelPositionRestore();
    provider.onRelocated(_at(1, cfi, page: 300, total: 300));
    await provider.saveAndClose();
    // Readers of the store add 1 to show it.
    expect(LastReadBookStore.instance.book?.page, 299);
    expect(LastReadBookStore.instance.book?.pageCount, 300);
  });

  test('macOS archive stubs are not comic pages', () {
    expect(isCbzPage('ch1/001.JPG'), isTrue);
    expect(isCbzPage('__MACOSX/ch1/._001.jpg'), isFalse);
    expect(isCbzPage('ch1/._001.jpg'), isFalse);
    expect(isCbzPage('ComicInfo.xml'), isFalse);
  });
}
