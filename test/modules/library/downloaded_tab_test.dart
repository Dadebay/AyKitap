import 'dart:io';

import 'package:aykitap/core/localization/strings/library_strings.dart';
import 'package:aykitap/core/models/library_book.dart';
import 'package:aykitap/core/services/book_access_service.dart';
import 'package:aykitap/core/services/book_open_history.dart';
import 'package:aykitap/core/services/downloaded_books_store.dart';
import 'package:aykitap/core/services/downloaded_files_store.dart';
import 'package:aykitap/core/services/subscription_service.dart';
import 'package:aykitap/modules/library/widgets/downloaded_tab.dart';
import 'package:aykitap/modules/library/widgets/library_book_cover.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory directory;
  late File firstFile;
  late File secondFile;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('aykitap-download-tab-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => directory.path);
    firstFile = await File('${directory.path}/first.epub').writeAsBytes([1]);
    secondFile = await File('${directory.path}/second.epub').writeAsBytes([2]);
    await DownloadedBooksStore.instance
        .add(const LibraryBook(id: 10, name: 'Downloaded book'));
    await DownloadedBooksStore.instance.add(
        const LibraryBook(id: 20, name: 'Metadata without a downloaded file'));
    await DownloadedFilesStore.instance.add(DownloadedFileEntry(
      bookId: 10,
      format: 'epub',
      path: firstFile.path,
      sizeBytes: 1,
      downloadedAt: DateTime(2026, 12, 5),
    ));
    await BookOpenHistory.instance.load();
    await BookAccessService.instance.load();
  });

  tearDownAll(() async => directory.delete(recursive: true));

  testWidgets(
      'shows only downloaded files and reacts to completed/deleted downloads',
      (tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<DownloadedBooksStore>.value(
            value: DownloadedBooksStore.instance),
        ChangeNotifierProvider<DownloadedFilesStore>.value(
            value: DownloadedFilesStore.instance),
        ChangeNotifierProvider<BookOpenHistory>.value(
            value: BookOpenHistory.instance),
        ChangeNotifierProvider<BookAccessService>.value(
            value: BookAccessService.instance),
        ChangeNotifierProvider<SubscriptionService>.value(
            value: SubscriptionService.instance),
      ],
      child: const MaterialApp(home: Scaffold(body: DownloadedTab())),
    ));
    await tester.pumpAndSettle();

    List<int> visibleBookIds() => tester
        .widgetList<LibraryBookCover>(find.byType(LibraryBookCover))
        .map((cover) => cover.book.id)
        .toList();
    expect(visibleBookIds(), [10]);

    // Saving catalogue metadata alone must not put a book on this shelf.
    await tester.runAsync(() => DownloadedBooksStore.instance
        .add(const LibraryBook(id: 30, name: 'New download')));
    await tester.pumpAndSettle();
    expect(visibleBookIds(), [10]);

    await tester.runAsync(() => DownloadedFilesStore.instance.add(
          DownloadedFileEntry(
            bookId: 30,
            format: 'epub',
            path: secondFile.path,
            sizeBytes: 1,
            downloadedAt: DateTime(2026, 12, 5),
          ),
        ));
    await tester.pumpAndSettle();
    expect(visibleBookIds(), [30, 10]);

    // File removal updates the shelf even if metadata still exists.
    await tester.runAsync(() => DownloadedFilesStore.instance.removeBook(10));
    await tester.pumpAndSettle();
    expect(visibleBookIds(), [30]);
    await tester.runAsync(() => DownloadedFilesStore.instance.removeBook(30));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryBookCover), findsNothing);
    expect(find.text(LibraryStrings.emptyDownloaded), findsOneWidget);
  });
}
