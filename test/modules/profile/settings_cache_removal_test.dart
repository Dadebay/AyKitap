import 'package:aykitap/core/localization/app_locale.dart';
import 'package:aykitap/core/localization/strings/notification_strings.dart';
import 'package:aykitap/core/localization/strings/settings_strings.dart';
import 'package:aykitap/core/services/revenue_cat_service.dart';
import 'package:aykitap/core/theme/theme_controller.dart';
import 'package:aykitap/modules/profile/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('settings keeps its controls without a clear cache action',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppTheme>.value(value: AppTheme.instance),
        ChangeNotifierProvider<AppLocale>.value(value: AppLocale.instance),
        ChangeNotifierProvider<RevenueCatService>.value(
            value: RevenueCatService.instance),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text(SettingsStrings.clearCache), findsNothing);
    expect(find.text(NotificationStrings.settingsLabel), findsOneWidget);
    expect(find.text(SettingsStrings.contactUs), findsOneWidget);
    expect(find.text(SettingsStrings.storeSubscription), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
