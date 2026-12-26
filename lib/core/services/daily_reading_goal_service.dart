import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/reading_day.dart';

/// A device-local reading goal aligned with the streak's 15-minute default.
/// The backend remains authoritative for granting the streak and rewards.
class DailyReadingGoalService extends ChangeNotifier {
  DailyReadingGoalService._();
  static final instance = DailyReadingGoalService._();

  static int get targetSeconds => instance._targetSeconds;
  int _targetSeconds = 15 * 60;
  static const _dayKey = 'daily_reading_goal_day';
  static const _secondsKey = 'daily_reading_goal_seconds';

  String? _day;
  int _seconds = 0;
  Future<void>? _loadFuture;
  Future<void> _write = Future.value();

  int get secondsToday {
    return _day == _today() ? _seconds : 0;
  }

  double get progress => (secondsToday / targetSeconds).clamp(0.0, 1.0);
  bool get completed => secondsToday >= targetSeconds;

  static String _today() {
    return readingDayKey();
  }

  void _rollDay() {
    final day = _today();
    if (_day == day) return;
    _day = day;
    _seconds = 0;
    notifyListeners();
    unawaited(_persist());
  }

  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final day = _today();
    _targetSeconds = prefs.getInt('daily_reading_goal_target_seconds') ?? 900;
    _day = day;
    final savedDay = DateTime.tryParse(prefs.getString(_dayKey) ?? '');
    // Previous releases stored unpadded dates, e.g. 2026-12-5.
    final legacyDay = day.split('-').map(int.parse).join('-');
    final sameDay = prefs.getString(_dayKey) == legacyDay ||
        (savedDay != null && savedDay.toIso8601String().startsWith(day));
    _seconds = sameDay ? prefs.getInt(_secondsKey) ?? 0 : 0;
    notifyListeners();
  }

  /// Use the backend's configured target and exact confirmed total once
  /// there are no unacknowledged reading events. Pending offline time stays
  /// visible locally until the server can reconcile overlap/backfills.
  Future<void> reconcileServer({required int goalMinutes, int? seconds}) async {
    await load();
    _rollDay();
    _targetSeconds = (goalMinutes > 0 ? goalMinutes : 15) * 60;
    if (seconds != null) _seconds = seconds;
    notifyListeners();
    await _persist();
  }

  Future<void> record(int seconds) async {
    if (seconds <= 0) return;
    await load();
    _rollDay();
    _seconds += seconds;
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() {
    final day = _day;
    final seconds = _seconds;
    _write = _write.catchError((_) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dayKey, day ?? _today());
      await prefs.setInt(_secondsKey, seconds);
      await prefs.setInt('daily_reading_goal_target_seconds', _targetSeconds);
    });
    return _write;
  }

  @visibleForTesting
  void resetForTest() {
    _day = null;
    _seconds = 0;
    _targetSeconds = 900;
    _loadFuture = null;
    _write = Future.value();
  }
}
