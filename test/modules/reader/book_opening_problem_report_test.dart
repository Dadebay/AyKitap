import 'dart:async';

import 'package:aykitap/core/localization/strings/reader_strings.dart';
import 'package:aykitap/modules/reader/utils/book_opening_problem_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('opening report includes diagnostic book, device and app details', () {
    final report = formatBookOpeningProblemReport(
      bookTitle: 'Господин прокурор',
      bookId: 42,
      catalogueBookId: null,
      fileName: 'Господин прокурор.epub',
      fileBytes: 1048576,
      device: 'samsung SM_A346E',
      os: 'Android 14 (SDK 34)',
      lowRam: 'false',
      appVersion: '1.1.8',
      buildNumber: '20',
      buildMode: 'release',
      at: DateTime.utc(2026, 12, 1, 8),
    );

    expect(report, contains('92% for 20+ seconds'));
    expect(report, contains('Господин прокурор'));
    expect(report, contains('1048576 bytes'));
    expect(report, contains('SM_A346E'));
    expect(report, contains('Android 14'));
    expect(report, contains('1.1.8+20 (release)'));
    expect(report, contains('2026-12-01T08:00:00.000Z'));
    expect(report.length, lessThan(500));
  });

  testWidgets('stalled-book prompt can be dismissed without a report',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) {
          return TextButton(
            onPressed: () => unawaited(BookOpeningProblemReport.prompt(
              context,
              bookTitle: 'Господин прокурор',
              bookId: 42,
              catalogueBookId: null,
              bookPath: '/tmp/test.epub',
            )),
            child: const Text('Open report prompt'),
          );
        }),
      ),
    ));

    await tester.tap(find.text('Open report prompt'));
    await tester.pumpAndSettle();
    expect(find.text(ReaderStrings.openingStalledTitle), findsOneWidget);
    await tester.tap(find.text(ReaderStrings.openingStalledLater));
    await tester.pumpAndSettle();
    expect(find.text(ReaderStrings.openingStalledTitle), findsNothing);
  });

  test('failure report preserves WebView diagnostics within the report limit',
      () {
    final report = formatBookOpeningProblemReport(
      bookTitle: 'Господин прокурор ${'long title ' * 20}',
      bookId: 2147483647,
      catalogueBookId: null,
      fileName: '${'long filename ' * 20}.epub',
      fileBytes: 1091489,
      device: 'samsung SM-S938B',
      os: 'Android 16 (SDK 36)',
      lowRam: 'false',
      appVersion: '2.0.0',
      buildNumber: '21',
      buildMode: 'release',
      at: DateTime.utc(2026, 12, 2),
      readerDiagnostics:
          'stage=archive_opened; WebView=com.google.android.webview 157.0.8103.50; error=renderer_crash',
      failed: true,
    );
    expect(report, contains('EPUB opening failed.'));
    expect(report, isNot(contains('92%')));
    expect(report, contains('stage=archive_opened'));
    expect(report, contains('157.0.8103.50'));
    expect(report, contains('renderer_crash'));
    expect(report, contains('SM-S938B'));
    expect(report.length, lessThanOrEqualTo(500));
  });

  testWidgets('failed-opening report does not claim a twenty-second stall',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (context) {
        return TextButton(
          onPressed: () => unawaited(BookOpeningProblemReport.prompt(
            context,
            bookTitle: 'Test book',
            bookId: 42,
            catalogueBookId: null,
            bookPath: '/tmp/test.epub',
            readerDiagnostics: 'stage=loading_reader_html',
            failed: true,
          )),
          child: const Text('Report failure'),
        );
      })),
    ));
    await tester.tap(find.text('Report failure'));
    await tester.pumpAndSettle();
    expect(find.text(ReaderStrings.openingFailedTitle), findsOneWidget);
    expect(find.text(ReaderStrings.openingStalledMessage), findsNothing);
    await tester.tap(find.text(ReaderStrings.openingStalledLater));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
