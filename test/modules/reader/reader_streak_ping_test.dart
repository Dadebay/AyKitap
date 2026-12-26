import 'package:aykitap/core/network/streak_endpoints.dart';
import 'package:aykitap/core/services/daily_reading_goal_service.dart';
import 'package:aykitap/core/services/streak_service.dart';
import 'package:aykitap/modules/reader/utils/read_pages_today.dart';
import 'package:aykitap/modules/reader/utils/reader_streak_ping.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_dio_adapter.dart';

class _TestStopwatch extends Stopwatch {
  _TestStopwatch(this.now);
  final DateTime Function() now;
  DateTime? _started;
  Duration _banked = Duration.zero;
  @override
  bool get isRunning => _started != null;
  @override
  Duration get elapsed =>
      _banked +
      (_started == null ? Duration.zero : now().difference(_started!));
  @override
  void start() => _started ??= now();
  @override
  void stop() {
    _banked = elapsed;
    _started = null;
  }

  @override
  void reset() {
    _banked = Duration.zero;
    if (isRunning) _started = now();
  }
}

Future<void> _drain(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
}

List<Map> _reports(FakeDioAdapter adapter) => [
      for (final request in adapter.requests
          .where((r) => r.path == StreakEndpoints.streakBatch))
        ...((request.data as Map)['events'] as List).cast<Map>(),
    ];
int _seconds(FakeDioAdapter adapter) =>
    _reports(adapter).fold(0, (total, r) => total + (r['seconds'] as int));
int _pages(FakeDioAdapter adapter) =>
    _reports(adapter).fold(0, (total, r) => total + (r['pages'] as int? ?? 0));

void main() {
  void resetServices() {
    SharedPreferences.setMockInitialValues({});
    StreakService.instance.resetForTest();
    DailyReadingGoalService.instance.resetForTest();
    ReadPagesToday.resetForTest();
  }

  tearDown(() => StreakService.instance.resetForTest());

  testWidgets('loading and a failed book never contribute reading time',
      (tester) async {
    resetServices();
    final adapter = FakeDioAdapter.install();
    final ping = ReaderStreakPing(
        stopwatch: _TestStopwatch(tester.binding.clock.now),
        now: tester.binding.clock.now);
    ping.start();
    await tester.pump(const Duration(minutes: 2));
    ping.clearPage();
    ping.start();
    await tester.pump(const Duration(minutes: 1));
    ping.flushResidual();
    await _drain(tester);
    expect(_seconds(adapter), 0);
    expect(DailyReadingGoalService.instance.secondsToday, 0);
  });

  testWidgets(
      'duplicate resume preserves time and both goals reach 15 minutes together',
      (tester) async {
    resetServices();
    final adapter = FakeDioAdapter.install();
    final ping = ReaderStreakPing(
        stopwatch: _TestStopwatch(tester.binding.clock.now),
        now: tester.binding.clock.now);
    ping.start();
    ping.onPage(0, bookKey: 3);
    await tester.pump(const Duration(seconds: 59));
    ping.start();
    await tester.pump(const Duration(seconds: 1));
    await _drain(tester);
    expect(_seconds(adapter), 60);
    await tester.pump(const Duration(minutes: 14));
    ping.flushResidual();
    ping.flushResidual();
    await _drain(tester);
    expect(_seconds(adapter), 900);
    expect(DailyReadingGoalService.instance.secondsToday, 900);
    expect(DailyReadingGoalService.instance.completed, isTrue);
  });

  testWidgets(
      'fractional time survives repeated pauses and background time is excluded',
      (tester) async {
    resetServices();
    final adapter = FakeDioAdapter.install();
    final ping = ReaderStreakPing(
        stopwatch: _TestStopwatch(tester.binding.clock.now),
        now: tester.binding.clock.now);
    ping.start();
    ping.onPage(0, bookKey: 4);
    await tester.pump(const Duration(milliseconds: 600));
    ping.flushResidual();
    await tester.pump(const Duration(minutes: 4));
    ping.start();
    await tester.pump(const Duration(milliseconds: 600));
    ping.flushResidual();
    ping.flushResidual();
    await _drain(tester);
    expect(_seconds(adapter), 1);
    expect(DailyReadingGoalService.instance.secondsToday, 1);
  });

  testWidgets(
      'different EPUB CFIs sharing one estimate count separately, re-reading does not',
      (tester) async {
    resetServices();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final adapter = FakeDioAdapter.install();
    final ping = ReaderStreakPing(
        stopwatch: _TestStopwatch(tester.binding.clock.now),
        now: tester.binding.clock.now);
    ping.start();
    // Page estimation can still be zero while readable text is on screen.
    ping.onPage(0, bookKey: 5, locationKey: 'epubcfi(/6/2!/4/2:0)');
    await tester.pump(const Duration(seconds: 10));
    await _drain(tester);
    ping.onPage(0, bookKey: 5, locationKey: 'epubcfi(/6/2!/4/6:0)');
    await tester.pump(const Duration(seconds: 10));
    // Close while the second page's asynchronous persistence is settling.
    ping.flushResidual();
    await _drain(tester);
    expect(_seconds(adapter), 20);
    expect(_pages(adapter), 2);
    ReadPagesToday.resetForTest(); // Simulate reopening the app.
    ping.start();
    ping.onPage(1, bookKey: 5, locationKey: 'epubcfi(/6/2!/4/2:0)');
    await tester.pump(const Duration(seconds: 10));
    ping.flushResidual();
    await _drain(tester);
    expect(_pages(adapter), 2);
  });

  testWidgets('quick page flicks count only the page actually dwelt on',
      (tester) async {
    resetServices();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final adapter = FakeDioAdapter.install();
    final ping = ReaderStreakPing(
        stopwatch: _TestStopwatch(tester.binding.clock.now),
        now: tester.binding.clock.now);
    ping.start();
    ping.onPage(0, bookKey: 6);
    await tester.pump(const Duration(seconds: 3));
    ping.onPage(1, bookKey: 6);
    await tester.pump(const Duration(seconds: 3));
    ping.onPage(2, bookKey: 6);
    await tester.pump(const Duration(seconds: 10));
    ping.flushResidual();
    await _drain(tester);
    expect(_pages(adapter), 1);
    expect(_seconds(adapter), 16);
  });
}
