import 'dart:convert';
import 'dart:io';

import 'package:aykitap/core/localization/localization_delegates.dart';
import 'package:aykitap/core/localization/strings/profile_strings.dart';
import 'package:aykitap/core/models/streak.dart';
import 'package:aykitap/core/network/auth_endpoints.dart';
import 'package:aykitap/core/network/dio_client.dart';
import 'package:aykitap/core/network/streak_endpoints.dart';
import 'package:aykitap/core/services/account_service.dart';
import 'package:aykitap/core/services/premium_access_service.dart';
import 'package:aykitap/core/services/streak_service.dart';
import 'package:aykitap/core/widgets/streak_week_row.dart';
import 'package:aykitap/modules/profile/profile_screen.dart';
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:dio/dio.dart';
// The profile still uses the legacy Material widget family.
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_dio_adapter.dart';

class _Connectivity extends ConnectivityPlatform {
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

Map<String, dynamic> _overview(int best) => {
      'current_streak': 0,
      'best_streak': best,
      'goal_min_minutes': 15,
      'today': {
        'date': '2026-12-05',
        'seconds': 0,
        'minutes': 0,
        'pages': 0,
        'goal_met': false,
      },
      'week': [
        for (var i = 0; i < 7; i++)
          {
            'weekday': i + 1,
            'date': i == 0 ? '2026-11-30' : '2026-12-0$i',
            'seconds': i >= 1 && i <= best ? 900 : 0,
            'minutes': i >= 1 && i <= best ? 15 : 0,
            'pages': i >= 1 && i <= best ? 5 : 0,
            'goal_met': i >= 1 && i <= best,
          }
      ],
      'months': <String, dynamic>{},
      'reward_rules': <Object>[],
    };

class _Adapter extends FakeDioAdapter {
  int best = 3;
  int get overviewRequests =>
      requests.where((r) => r.path == StreakEndpoints.streakMe).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final data = options.path == StreakEndpoints.streakMe
        ? _overview(best)
        : options.path == AuthEndpoints.me
            ? {'id': 7, 'phone': '', 'username': 'Reader', 'balance': 0}
            : <String, dynamic>{};
    return ResponseBody.fromString(jsonEncode({'data': data}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }
}

Future<void> _drain(WidgetTester tester) async {
  // Allow the avatar-file read to complete and Dio's queued callbacks to run.
  for (var i = 0; i < 10; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    await tester.pump(const Duration(milliseconds: 1));
  }
}

Widget _app({bool active = true}) => MultiProvider(
      providers: [
        ChangeNotifierProvider<AccountService>.value(
            value: AccountService.instance),
        ChangeNotifierProvider<PremiumAccessService>.value(
            value: PremiumAccessService.instance),
        ChangeNotifierProvider<StreakService>.value(
            value: StreakService.instance),
      ],
      child: MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: kAppSupportedLocales,
        home: ProfileScreen(isActive: active),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late ConnectivityPlatform previousConnectivity;
  late _Adapter adapter;

  setUpAll(() async {
    directory =
        await Directory.systemTemp.createTemp('aykitap-profile-streak-');
  });
  tearDownAll(() async => directory.delete(recursive: true));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    StreakService.instance.resetForTest();
    StreakService.instance
        .debugSeedOverviewForTesting(StreakOverview.fromJson(_overview(1)));
    previousConnectivity = ConnectivityPlatform.instance;
    ConnectivityPlatform.instance = _Connectivity();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => directory.path)
      ..setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => switch ((call.arguments as Map?)?['key']) {
                'bearer_token' => 'test-token',
                'auth_user_id' => '7',
                'auth_name' => 'Reader',
                _ => null,
              });
    adapter = _Adapter();
    DioClient.instance.httpClientAdapter = adapter;
  });
  tearDown(() {
    StreakService.instance.resetForTest();
    ConnectivityPlatform.instance = previousConnectivity;
  });

  testWidgets(
      'opening profile refreshes stale best/week without opening streak page',
      (tester) async {
    await tester.pumpWidget(_app());
    await _drain(tester);
    expect(adapter.overviewRequests, 1);
    expect(find.text(ProfileStrings.bestStreak(3)), findsOneWidget);
    expect(tester.widget<StreakWeekRow>(find.byType(StreakWeekRow)).weekRead,
        [false, true, true, true, false, false, false]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'returning to the kept-alive profile refreshes while preserving its State',
      (tester) async {
    await tester.pumpWidget(_app(active: false));
    await _drain(tester);
    expect(adapter.overviewRequests, 0);
    final state = tester.state(find.byType(ProfileScreen));
    await tester.pumpWidget(_app());
    await _drain(tester);
    expect(tester.state(find.byType(ProfileScreen)), same(state));
    expect(adapter.overviewRequests, 1);
    expect(find.text(ProfileStrings.bestStreak(3)), findsOneWidget);
    await tester.pumpWidget(_app(active: false));
    adapter.best = 4;
    await tester.pumpWidget(_app());
    await _drain(tester);
    expect(adapter.overviewRequests, 2);
    expect(find.text(ProfileStrings.bestStreak(4)), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(
        WidgetsBinding.instance.removeObserver(state as WidgetsBindingObserver),
        isFalse);
  });

  testWidgets(
      'app resume refreshes the visible profile but not an inactive tab',
      (tester) async {
    await tester.pumpWidget(_app());
    await _drain(tester);
    expect(adapter.overviewRequests, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _drain(tester);
    expect(adapter.overviewRequests, 2);
    await tester.pumpWidget(_app(active: false));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _drain(tester);
    expect(adapter.overviewRequests, 2);
    await tester.pumpWidget(const SizedBox());
  });
}
