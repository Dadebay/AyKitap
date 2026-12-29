import 'dart:async';

import 'package:aykitap/core/localization/app_locale.dart';
import 'package:aykitap/core/theme/theme_controller.dart';
import 'package:aykitap/main.dart';
// Both libraries coexist in the app until the Material migration is complete.
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart' as legacy;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all bundled Gilroy faces load as real fonts, not system fallback',
      () async {
    const text = 'iii WWW Aa kitap 123';
    double width(String family) {
      final painter = mui.TextPainter(
        text: mui.TextSpan(
          text: text,
          style: mui.TextStyle(fontFamily: family, fontSize: 32),
        ),
        textDirection: mui.TextDirection.ltr,
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    final fallbackWidth = width('Ahem');
    for (final face in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final family = 'GilroyAssetCheck$face';
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/Gilroy-$face.ttf'));
      await loader.load();
      expect(width(family), greaterThan(0));
      expect(width(family), isNot(closeTo(fallbackWidth, 0.01)),
          reason: '$face must render using the actual bundled font');
    }
  });

  for (final dark in [true, false]) {
    testWidgets(
        'Gilroy reaches both Material systems in ${dark ? 'dark' : 'light'} mode',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AppTheme.instance.setDark(dark);
      String? legacyFont;
      String? muiFont;
      String? inheritedFont;
      legacy.Brightness? legacyBrightness;

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AppTheme>.value(value: AppTheme.instance),
          ChangeNotifierProvider<AppLocale>.value(value: AppLocale.instance),
        ],
        child: mui.Builder(builder: (context) {
          // Use the real root theme and builder without booting the splash's
          // network/services; the probe acts as a legacy application screen.
          final app = const AykitapApp().build(context) as mui.MaterialApp;
          return mui.MaterialApp(
            theme: app.theme,
            locale: app.locale,
            supportedLocales: app.supportedLocales,
            localizationsDelegates: app.localizationsDelegates,
            builder: app.builder,
            home: legacy.Scaffold(body: mui.Builder(builder: (context) {
              legacyFont =
                  legacy.Theme.of(context).textTheme.bodyMedium?.fontFamily;
              muiFont = mui.Theme.of(context).textTheme.bodyMedium?.fontFamily;
              inheritedFont = mui.DefaultTextStyle.of(context).style.fontFamily;
              legacyBrightness = legacy.Theme.of(context).brightness;
              return const legacy.Text('Gilroy screen');
            })),
          );
        }),
      ));
      await tester.pump();
      expect(legacyFont, 'Gilroy');
      expect(muiFont, 'Gilroy');
      expect(inheritedFont, 'Gilroy');
      expect(legacyBrightness,
          dark ? legacy.Brightness.dark : legacy.Brightness.light);

      final navigator =
          mui.Navigator.of(tester.element(find.text('Gilroy screen')));
      for (final useLegacyRoute in [true, false]) {
        final routeFonts = <String?>[];
        mui.Widget probe(mui.BuildContext context) {
          routeFonts
              .add(legacy.Theme.of(context).textTheme.bodyMedium?.fontFamily);
          routeFonts.add(
              legacy.Theme.of(context).primaryTextTheme.titleLarge?.fontFamily);
          routeFonts
              .add(mui.Theme.of(context).textTheme.bodyMedium?.fontFamily);
          return const mui.Text('Next screen');
        }

        final mui.Route<void> route = useLegacyRoute
            ? legacy.MaterialPageRoute<void>(
                builder: (_) =>
                    legacy.Scaffold(body: mui.Builder(builder: probe)))
            : mui.MaterialPageRoute<void>(
                builder: (_) =>
                    mui.Scaffold(body: mui.Builder(builder: probe)));
        unawaited(navigator.push(route));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(routeFonts, isNotEmpty);
        expect(routeFonts, everyElement('Gilroy'));
        navigator.pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
      // Disposes the real builder's festive overlay/timer as well.
      await tester.pumpWidget(const mui.SizedBox.shrink());
    });
  }
}
