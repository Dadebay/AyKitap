import 'package:aykitap/core/services/streak_service.dart';
import 'package:aykitap/modules/reader/provider/reader_provider.dart';
import 'package:aykitap/modules/reader/widgets/secure_reader_scope.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakura_epub/sakura_epub.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_dio_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    StreakService.instance.resetForTest();
  });

  Future<void> saveAtPage(ReaderProvider provider) async {
    provider.onRelocated(EpubLocation(
      startCfi: 'epubcfi(/6/4)',
      endCfi: 'epubcfi(/6/4)',
      progress: 0.25,
      page: 10,
      totalPages: 40,
    ));
    await provider.saveAndClose();
    provider.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  test('imported EPUB saves locally without POSTing progress', () async {
    final adapter = FakeDioAdapter.install();
    final provider = ReaderProvider();
    await provider.initialize(bookId: 1321652640, bookTitle: 'Imported EPUB');
    await saveAtPage(provider);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('book_1321652640_progress'), 0.25);
    expect(
        adapter.requests.where((r) => r.path.endsWith('/progress')), isEmpty);
  });

  test('catalogue EPUB reports progress using the real catalogue id', () async {
    final adapter = FakeDioAdapter.install();
    final provider = ReaderProvider();
    await provider.initialize(
      bookId: 777,
      bookTitle: 'Catalogue EPUB',
      catalogueBookId: 42,
    );
    await saveAtPage(provider);

    expect(
      adapter.requests
          .where((r) => r.path.endsWith('/progress'))
          .map((r) => r.path),
      contains('/books/42/progress'),
    );
  });

  testWidgets('imported book skips catalogue access lookup', (tester) async {
    final adapter = FakeDioAdapter.install();
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [SecureReaderScope(bookId: null)]),
    ));
    await tester.pump();
    expect(adapter.requests.where((r) => r.path.startsWith('/books/')), isEmpty);
  });
}
