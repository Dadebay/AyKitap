import 'dart:convert';

import 'package:aykitap/core/models/reading_event.dart';
import 'package:aykitap/core/models/streak.dart';
import 'package:aykitap/core/network/dio_client.dart';
import 'package:aykitap/core/network/streak_endpoints.dart';
import 'package:aykitap/core/services/daily_reading_goal_service.dart';
import 'package:aykitap/core/services/reading_event_queue.dart';
import 'package:aykitap/core/services/streak_service.dart';
import 'package:aykitap/core/utils/reading_day.dart';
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
String get _yesterday => readingDay()
    .subtract(const Duration(days: 1))
    .toIso8601String()
    .substring(0, 10);
Map<String, dynamic> _overview() => {
      'today': _day(readingDayKey()),
      'current_streak': 29,
      'best_streak': 29,
      'goal_min_minutes': 15,
      'backfill_days': 7,
      'week': [],
      'months': {
        'this_month': {
          'month': readingDayKey().substring(0, 7),
          'seconds': 959,
          'minutes': 15,
          'pages': 16,
          'days_met': 1
        }
      },
      'reward_rules': [],
    };
ReadingEvent _event() => ReadingEvent.create(
    startedAt: DateTime.parse('2026-12-04T18:40:00Z'),
    endedAt: DateTime.parse('2026-12-04T18:55:00Z'),
    seconds: 900,
    pages: 16);

class _Backend extends FakeDioAdapter {
  bool failBatch = false;
  bool failOverview = false;
  List<String>? statuses;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    requests.add(options);
    var status = 200;
    Map<String, dynamic> data = _overview();
    if (options.path == StreakEndpoints.streakBatch) {
      final prefs = await SharedPreferences.getInstance();
      final persisted = prefs.getString('reading_events_v1_unassigned');
      expect(persisted, isNotNull,
          reason: 'Must persist before the first HTTP request');
      final events = (options.data as Map)['events'] as List;
      expect(events.length, inInclusiveRange(1, 500));
      for (final event in events) {
        expect(persisted, contains((event as Map)['event_id']));
      }
      if (failBatch) status = 503;
      data = {
        ...data,
        'results': [
          for (var i = 0; i < events.length; i++)
            {
              'event_id': (events[i] as Map)['event_id'],
              'status': statuses == null ? 'accepted' : statuses![i],
            }
        ],
        'days': [_day(_yesterday, seconds: 900, pages: 16)],
        'rewards': [],
      };
    } else if (options.path == StreakEndpoints.streakMe && failOverview) {
      status = 503;
    } else if (options.path == StreakEndpoints.streakReport) {
      data = {...data, 'rewards': []};
    }
    return ResponseBody.fromString(jsonEncode({'data': data}), status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        });
  }

  List<RequestOptions> get batches =>
      requests.where((r) => r.path == StreakEndpoints.streakBatch).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Backend backend;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    StreakService.instance.resetForTest();
    DailyReadingGoalService.instance.resetForTest();
    FakeDioAdapter.install();
    backend = _Backend();
    DioClient.instance.httpClientAdapter = backend;
  });
  tearDown(() => StreakService.instance.resetForTest());

  test(
      'network failure retains event; a restart retries identical ID/timestamps/payload',
      () async {
    backend.failBatch = true;
    final event = _event();
    await StreakService.instance.recordReadingEvent(event);
    await StreakService.instance.syncPendingReading();
    expect(await ReadingEventQueue().pending('unassigned'), hasLength(1));
    final firstPayload = backend.batches.single.data;
    StreakService.instance.resetForTest();
    backend.failBatch = false;
    await StreakService.instance.syncPendingReading();
    expect(backend.batches.last.data, firstPayload);
    expect(await ReadingEventQueue().pending('unassigned'), isEmpty);
    expect(StreakService.instance.currentStreak, 29);
    expect(
        StreakService.instance.history
            .firstWhere((d) => d.seconds == 900)
            .date
            .day,
        DateTime.parse(_yesterday).day);
    expect(StreakService.instance.thisMonth!.seconds, 959);
  });

  test(
      'legacy pending totals tagged to another account are not uploaded or erased',
      () async {
    SharedPreferences.setMockInitialValues(
        {'streak_pending_seconds': 60, 'streak_pending_owner': 1});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => (call.arguments as Map?)?['key'] == 'auth_user_id'
                ? '2'
                : null);
    await StreakService.instance.syncPendingReading();
    expect(backend.requests, isEmpty);
    expect(
        (await SharedPreferences.getInstance())
            .getInt('streak_pending_seconds'),
        60);
  });

  test(
      'a malformed stored queue is retained and does not crash synchronization',
      () async {
    SharedPreferences.setMockInitialValues(
        {'reading_events_v1_unassigned': 'damaged JSON'});
    await StreakService.instance.syncPendingReading();
    expect(backend.batches, isEmpty);
    expect(
        (await SharedPreferences.getInstance())
            .getString('reading_events_v1_unassigned'),
        'damaged JSON');
  });

  test(
      'all four terminal statuses are removed; unknown acknowledgement is retained',
      () async {
    final queue = ReadingEventQueue();
    final events = List.generate(5, (_) => _event());
    for (final event in events) {
      await queue.add('unassigned', event);
    }
    backend.statuses = [
      'accepted',
      'duplicate',
      'conflict',
      'rejected',
      'unknown'
    ];
    await StreakService.instance.syncPendingReading();
    final pending = await queue.pending('unassigned');
    expect(pending.single.id, events.last.id);
    expect(backend.batches, hasLength(1));
  });

  test(
      'batches are capped at 500 and continue with the remaining persisted events',
      () async {
    final queue = ReadingEventQueue();
    for (var i = 0; i < 501; i++) {
      await queue.add('unassigned', _event());
    }
    await StreakService.instance.syncPendingReading();
    expect(
        backend.batches.map((r) => ((r.data as Map)['events'] as List).length),
        [500, 1]);
    expect(await queue.pending('unassigned'), isEmpty);
  });

  test(
      'legacy totals use the legacy API, are chunked at 86400, and never acquire invented dates',
      () async {
    SharedPreferences.setMockInitialValues(
        {'streak_pending_seconds': 90000, 'streak_pending_pages': 30});
    final event = _event();
    await StreakService.instance.recordReadingEvent(event);
    await StreakService.instance.syncPendingReading();
    final legacy = backend.requests
        .where((r) => r.path == StreakEndpoints.streakReport)
        .toList();
    expect(legacy.map((r) => (r.data as Map)['seconds']), [86400, 3600]);
    expect(backend.requests.first.path, StreakEndpoints.streakReport);
    for (final request in legacy) {
      expect((request.data as Map).containsKey('started_at'), isFalse);
    }
    expect(((backend.batches.single.data as Map)['events'] as List).single,
        event.toJson());
    await StreakService.instance.syncPendingReading();
    expect(
        backend.requests.where((r) => r.path == StreakEndpoints.streakReport),
        hasLength(2));
  });

  test(
      'backfilled days update weekly/history state even if the follow-up overview fails',
      () async {
    final today = readingDay();
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final overview = {
      ..._overview(),
      'week': [
        for (var i = 0; i < 7; i++)
          {
            ..._day(monday
                .add(Duration(days: i))
                .toIso8601String()
                .substring(0, 10)),
            'weekday': i + 1,
          }
      ]
    };
    StreakService.instance
        .debugSeedOverviewForTesting(StreakOverview.fromJson(overview));
    backend.failOverview = true;
    await StreakService.instance.recordReadingEvent(_event());
    await StreakService.instance.syncPendingReading();
    expect(StreakService.instance.currentStreak, 29);
    expect(StreakService.instance.history.any((d) => d.seconds == 900), isTrue);
    if (today.weekday > 1)
      expect(StreakService.instance.weekRead[today.weekday - 2], isTrue);
    expect(await ReadingEventQueue().pending('unassigned'), isEmpty);
  });
}
