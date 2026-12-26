import 'dart:io';

import 'package:aykitap/core/models/book_detail.dart';
import 'package:aykitap/core/models/library_book.dart';
import 'package:aykitap/core/network/api_exception.dart';
import 'package:aykitap/core/services/book_download_service.dart';
import 'package:aykitap/core/services/downloaded_books_store.dart';
import 'package:aykitap/core/services/downloaded_files_store.dart';
import 'package:aykitap/core/services/storage_cleaner.dart';
import 'package:aykitap/core/utils/stable_hash.dart';
import 'package:aykitap/modules/library/widgets/shelf_delete.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_dio_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

  Future<File> write(String path, [int size = 4096]) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsBytes(List.filled(size, 1));
  }

  Future<Directory> seedBook(int id, {bool register = true}) async {
    final dir = Directory('${root.path}/books/$id');
    for (final format in ['epub', 'pdf', 'cbz']) {
      final file = await write('${dir.path}/book.$format');
      final key = stableBookKey(file.path).toRadixString(16);
      await write('${root.path}/cbz_pages/$key/page.jpg');
      await write('${root.path}/pdf_reflow/v4/$key/reflow.epub');
      if (register) {
        await DownloadedFilesStore.instance.add(DownloadedFileEntry(
          bookId: id,
          format: format,
          path: file.path,
          sizeBytes: await file.length(),
          downloadedAt: DateTime(2026, 12, 5),
        ));
      }
    }
    await write('${dir.path}/old-format.epub');
    await write('${dir.path}/interrupted.cbz.part');
    await DownloadedBooksStore.instance
        .add(LibraryBook(id: id, name: 'Book $id'));
    return dir;
  }

  Future<void> expectFilesRemoved(int id, Directory dir) async {
    expect(await dir.exists(), isFalse);
    expect(DownloadedFilesStore.instance.hasAnyFile(id), isFalse);
    expect(DownloadedBooksStore.instance.isDownloaded(id), isFalse);
    for (final format in ['epub', 'pdf', 'cbz']) {
      final key = stableBookKey('${dir.path}/book.$format').toRadixString(16);
      expect(await Directory('${root.path}/cbz_pages/$key').exists(), isFalse);
      expect(
          await Directory('${root.path}/pdf_reflow/v4/$key').exists(), isFalse);
    }
    // Removing one book must not delete other downloads or personal files.
    expect(await File('${root.path}/books/9999/book.epub').exists(), isTrue);
    expect(await File('${root.path}/personal-notes.txt').exists(), isTrue);
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('aykitap-shelf-storage-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => root.path);
    await seedBook(9999);
    await write('${root.path}/personal-notes.txt');
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    await root.delete(recursive: true);
  });

  for (final shelf in ShelfRemoval.values) {
    test('removing from ${shelf.name} frees the book and its derived storage',
        () async {
      final adapter = FakeDioAdapter.install();
      final id = 100 + shelf.index;
      final dir = await seedBook(id);
      final before = await StorageCleaner.usedBytes();

      await shelf.apply(id);

      expect(adapter.requests.single.method, 'DELETE');
      await expectFilesRemoved(id, dir);
      expect(await StorageCleaner.usedBytes(), lessThan(before));
    });
  }

  test('the favorite heart toggle retains the downloaded file', () async {
    FakeDioAdapter.install();
    final dir = await seedBook(200);

    await ShelfRemoval.favorite.apply(200, removeDownload: false);

    expect(await File('${dir.path}/book.epub').exists(), isTrue);
    expect(DownloadedFilesStore.instance.hasAnyFile(200), isTrue);
    await StorageCleaner.removeDownloadedBook(200);
  });

  test('failed shelf removal keeps the download available', () async {
    FakeDioAdapter.install(statusCode: 500);
    final dir = await seedBook(201);

    await expectLater(
        ShelfRemoval.reading.apply(201), throwsA(isA<ApiException>()));

    expect(await File('${dir.path}/book.epub').exists(), isTrue);
    expect(DownloadedFilesStore.instance.hasAnyFile(201), isTrue);
    await StorageCleaner.removeDownloadedBook(201);
  });

  test('unindexed book files and caches are removed without a global sweep',
      () async {
    final dir = await seedBook(202, register: false);

    await DownloadedFilesStore.instance.removeBook(202);
    await DownloadedBooksStore.instance.remove(202);

    await expectFilesRemoved(202, dir);
  });

  test('removal cancels a download before it can restore a local file',
      () async {
    final dir = await seedBook(203, register: false);
    final download = BookDownloadService.instance.ensureDownloaded(
      bookId: 203,
      file: const BookFile(
          id: 1, fileKey: 'book.epub', fileFormat: 'epub', fileSize: 4096),
    );
    final cancelled = expectLater(download, throwsA(isA<DioException>()));

    await StorageCleaner.removeDownloadedBook(203);
    await cancelled;

    expect(BookDownloadService.instance.hasActiveDownloads, isFalse);
    await expectFilesRemoved(203, dir);
  });
}
