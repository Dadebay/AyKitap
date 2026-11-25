import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aykitap/core/localization/strings/reader_strings.dart';
import 'package:aykitap/modules/reader/widgets/reader_completion_card.dart';

void main() {
  testWidgets('last-page card offers home and bookshelf once per tap',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final leaving = Completer<void>();
    var homeCalls = 0;
    var shelfCalls = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned(
            bottom: 54,
            left: 0,
            right: 0,
            child: ReaderCompletionCard(
              onHome: () async {
                homeCalls++;
                await leaving.future;
              },
              onShelf: () async => shelfCalls++,
            ),
          ),
        ]),
      ),
    ));

    expect(find.text(ReaderStrings.completionTitle), findsOneWidget);
    await tester.tap(find.text(ReaderStrings.completionHome));
    await tester.pump();
    await tester.tap(find.text(ReaderStrings.completionShelf));
    expect(homeCalls, 1);
    expect(shelfCalls, 0);

    leaving.complete();
    await tester.pump();
    await tester.tap(find.text(ReaderStrings.completionShelf));
    expect(shelfCalls, 1);
    expect(tester.takeException(), isNull);
  });
}
