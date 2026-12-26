import 'dart:async';
import 'dart:convert';

import 'package:aykitap/core/models/streak.dart';
import 'package:aykitap/core/network/dio_client.dart';
import 'package:aykitap/core/network/streak_endpoints.dart';
import 'package:aykitap/core/services/streak_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_dio_adapter.dart';

Map<String, dynamic> _day(String date, {int seconds = 0, int pages = 0}) => {
      'date': date,
      'seconds': seconds,
      'minutes': seconds ~/ 60,
      'pages': pages,
      'goal_met': seconds >= 900,
    };

Map<String, dynamic> _overviewJson(
        {int seconds = 0, int pages = 0, int streak = 27}) =>
    {
      'current_streak': streak,
      'best_streak': 28,
      'goal_min_minutes': 15,
      'today': _day('2026-12-05', seconds: seconds, pages: pages),
      'week': [
        for (var i = 0; i < 7; i++)
          {
            'weekday': i + 1,
            ..._day('2026-${i < 1 ? '11-30' : '12-0$i'}'),
          }
      ],
      'months': {
        'this_month': {
          'month': '2026-12',
          'pages': 100 + pages,
          'minutes': 150 + seconds ~/ 60,
          'days_met': 4 + (seconds >= 900 ? 1 : 0)
        },
        'last_month': {
          'month': '2026-11',
          'pages': 200,
          'minutes': 300,
          'days_met': 23
        },
      },
      'reward_rules': <Object>[],
    };

StreakReportResult _report(
        {String date = '2026-12-05',
        int seconds = 900,
        int pages = 20,
        int streak = 28}) =>
    StreakReportResult.fromJson({
      'today': _day(date, seconds: seconds, pages: pages),
      'current_streak': streak,
      'best_streak': 28,
      'rewards': <Object>[],
    });

class _Adapter extends FakeDioAdapter {
  _Adapter(this.response);
  final FutureOr<Map<String, dynamic>> Function(RequestOptions) response;
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return ResponseBody.fromString(
        jsonEncode({'data': await response(options)}), 200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    StreakService.instance.resetForTest();
    FakeDioAdapter.install();
  });
  tearDown(() => StreakService.instance.resetForTest());

  test(
      'a report received before overview still shows confirmed streak and reading',
      () {
    final service = StreakService.instance;
    service.debugApplyReportForTesting(_report());
    expect(service.currentStreak, 28);
    expect(service.todayPages, 20);
    expect(service.today!.seconds, 900);
    expect(service.weekRead, [false, false, false, false, false, true, false]);
    expect(service.history.single.pages, 20);
  });

  test('report updates monthly totals and history once per goal completion',
      () async {
    final service = StreakService.instance;
    service
        .debugSeedOverviewForTesting(StreakOverview.fromJson(_overviewJson()));
    service.debugApplyReportForTesting(_report());
    expect(service.thisMonth!.pages, 120);
    expect(service.thisMonth!.minutes, 165);
    expect(service.thisMonth!.daysMet, 5);
    expect(service.lastMonth!.pages, 200);
    service.debugApplyReportForTesting(_report(seconds: 960, pages: 21));
    expect(service.thisMonth!.pages, 121);
    expect(service.thisMonth!.minutes, 166);
    expect(service.thisMonth!.daysMet, 5);
    expect(service.history, hasLength(1));
    expect(service.history.single.pages, 21);
    // Values lower than a previous streak on a later day can be legitimate.
    service.debugApplyReportForTesting(
        _report(date: '2026-12-07', seconds: 60, pages: 1, streak: 0));
    expect(service.currentStreak, 0);
    expect(service.history, hasLength(2));
    expect(service.thisMonth!.pages, 122);
    expect(service.thisMonth!.daysMet, 5);
    expect(service.weekRead, everyElement(isFalse));
  });

  test('history from an old session cannot repopulate the next account cache',
      () async {
    final started = Completer<void>();
    final response = Completer<Map<String, dynamic>>();
    DioClient.instance.httpClientAdapter = _Adapter((options) {
      started.complete();
      return response.future;
    });
    final service = StreakService.instance;
    final history = service.loadHistory();
    await started.future;
    service.clearForSignedOutUser();
    response.complete({
      'total': 1,
      'page': 1,
      'limit': 30,
      'items': [_day('2026-12-04', seconds: 900, pages: 16)]
    });
    await history;
    expect(service.history, isEmpty);
  });

  test('an old overview response cannot overwrite a newer successful report',
      () async {
    final started = Completer<void>();
    final response = Completer<Map<String, dynamic>>();
    DioClient.instance.httpClientAdapter = _Adapter((options) {
      started.complete();
      return response.future;
    });
    final service = StreakService.instance;
    service
        .debugSeedOverviewForTesting(StreakOverview.fromJson(_overviewJson()));
    final refresh = service.refresh();
    await started.future;
    service.debugApplyReportForTesting(_report());
    response.complete(_overviewJson(streak: 0));
    await refresh;
    expect(service.currentStreak, 28);
    expect(service.today!.seconds, 900);
    expect(service.thisMonth!.pages, 120);
    expect(service.thisMonth!.daysMet, 5);
  });

  test(
      'history in flight cannot replace the newly reported day with old values',
      () async {
    final started = Completer<void>();
    final response = Completer<Map<String, dynamic>>();
    DioClient.instance.httpClientAdapter = _Adapter((options) {
      expect(options.path, StreakEndpoints.streakHistory);
      started.complete();
      return response.future;
    });
    final service = StreakService.instance;
    final history = service.loadHistory();
    await started.future;
    service.debugApplyReportForTesting(_report());
    response.complete({
      'total': 2,
      'page': 1,
      'limit': 30,
      'items': [
        _day('2026-12-05', seconds: 60, pages: 1),
        _day('2026-12-04', seconds: 1000, pages: 10),
      ]
    });
    await history;
    expect(service.history, hasLength(2));
    expect(service.history.first.pages, 20);
    expect(service.history.first.minutes, 15);
  });

  test(
      'refresh requests share one in-flight request, later refresh fetches again',
      () async {
    final started = Completer<void>();
    final response = Completer<Map<String, dynamic>>();
    var calls = 0;
    DioClient.instance.httpClientAdapter = _Adapter((options) {
      calls++;
      if (calls == 1) {
        started.complete();
        return response.future;
      }
      return _overviewJson(seconds: 900, pages: 20, streak: 28);
    });
    final service = StreakService.instance;
    final first = service.refresh();
    final second = service.refresh();
    await started.future;
    response.complete(_overviewJson());
    await Future.wait([first, second]);
    expect(calls, 1);
    await service.refresh();
    expect(calls, 2);
    expect(service.currentStreak, 28);
  });
}
