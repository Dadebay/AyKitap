import 'package:aykitap/core/widgets/app_logo.dart';
import 'package:aykitap/core/widgets/snowfall.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the New Year season comes back every year', () {
    for (final year in [2026, 2027, 2031]) {
      expect(isNewYearSeason(DateTime(year, 11, 30, 23, 59)), isFalse);
      expect(isNewYearSeason(DateTime(year, 12, 1)), isTrue);
      expect(isNewYearSeason(DateTime(year + 1, 1, 15, 23, 59)), isTrue);
      expect(isNewYearSeason(DateTime(year + 1, 1, 16)), isFalse);
    }
  });

  testWidgets('the drawn logo ends on the real artwork', (tester) async {
    for (final t in [0.0, 0.5, 0.9, 1.0]) {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: AnimatedAppLogo(
              animation: AlwaysStoppedAnimation(t), size: 116, radius: 28),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.byType(AppLogo), t > 0.8 ? findsOneWidget : findsNothing);
    }
  });
}
