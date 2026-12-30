import 'package:aykitap/modules/reader/widgets/secure_reader_scope.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:no_screenshot/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('screenshots are blocked only while a subscription book is read',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'subscription_flag_books_v2': ['1:1', '2:0'],
    });
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel(screenshotMethodChannel), (call) async {
      calls.add(call.method);
      return true;
    });

    Future<void> show(Widget child) async {
      await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr, child: Stack(children: [child])));
      await tester.pump(const Duration(milliseconds: 100));
    }

    await show(const SecureReaderScope(key: ValueKey(2), bookId: 2));
    expect(calls, isEmpty);
    await show(const SecureReaderScope(key: ValueKey(1), bookId: 1));
    expect(calls.first, screenShotOffConst);
    await show(const SizedBox());
    expect(calls.last, screenShotOnConst);
  });
}
