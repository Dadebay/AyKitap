import 'package:aykitap/core/services/device_tier.dart';
import 'package:aykitap/modules/reader/widgets/book_opening_overlay.dart';
import 'package:aykitap/modules/reader/widgets/reader_loading_overlay.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await DeviceTier.init();
    // Widget tests require the scheduler clock to stay at its default rate.
    timeDilation = 1.0;
  });

  testWidgets('EPUB opening shows Lottie', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: BookOpeningOverlay(
          bgColor: Colors.black,
          loaded: false,
          onDone: () {},
        ),
      ),
    ));

    expect(find.byType(Lottie), findsOneWidget);
  });

  testWidgets('reports a stall only after 20 seconds at 92%', (tester) async {
    var stalls = 0;
    await tester.pumpWidget(MaterialApp(
      home: BookOpeningOverlay(
        bgColor: Colors.black,
        loaded: false,
        onDone: () {},
        onStalled: () => stalls++,
      ),
    ));

    await tester.pump(const Duration(milliseconds: 3200));
    expect(find.text('92%'), findsOneWidget);
    await tester.pump(const Duration(seconds: 19));
    expect(stalls, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(stalls, 1);
    await tester.pump(const Duration(seconds: 5));
    expect(stalls, 1);
  });

  testWidgets('does not report when the book finishes opening', (tester) async {
    var stalls = 0;
    await tester.pumpWidget(MaterialApp(
      home: BookOpeningOverlay(
        bgColor: Colors.black,
        loaded: false,
        onDone: () {},
        onStalled: () => stalls++,
      ),
    ));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(MaterialApp(
      home: BookOpeningOverlay(
        bgColor: Colors.black,
        loaded: true,
        onDone: () {},
        onStalled: () => stalls++,
      ),
    ));
    await tester.pump(const Duration(seconds: 25));
    await tester.pump(const Duration(milliseconds: 500));
    expect(stalls, 0);
  });

  testWidgets('does not report after leaving the reader', (tester) async {
    var stalls = 0;
    await tester.pumpWidget(MaterialApp(
      home: BookOpeningOverlay(
        bgColor: Colors.black,
        loaded: false,
        onDone: () {},
        onStalled: () => stalls++,
      ),
    ));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 24));
    expect(stalls, 0);
  });

  testWidgets('PDF and CBZ loading shows Lottie', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            ReaderLoadingOverlay(
              backgroundColor: Colors.black,
              isDarkSurface: true,
              message: 'Opening book',
            ),
          ],
        ),
      ),
    ));

    expect(find.byType(Lottie), findsOneWidget);
  });
}
