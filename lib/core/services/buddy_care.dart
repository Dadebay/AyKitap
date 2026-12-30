import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../utils/reading_day.dart';
import 'app_prefs.dart';
import 'auth_session.dart';
import 'daily_reading_goal_service.dart';
import 'streak_service.dart';

/// How well the reader looks after the buddy: it lives on reading.
///
/// Every day without the daily goal makes it worse, every day with it makes
/// it one step better. Kept on the phone, per account.
class BuddyCare extends ChangeNotifier {
  BuddyCare({Future<int?> Function()? userId})
      : _userId = userId ?? AuthSession.getUserId;

  static final instance = BuddyCare();

  /// Best streak, in days, that earns each [BuddyOutfit].
  static const outfitDays = [3, 7, 14, 30];

  final Future<int?> Function() _userId;
  bool _listening = false;
  bool _loaded = false;
  int? _user;

  /// The last day the goal was met, or the day the buddy moved in.
  int _day = 0;

  /// Steps still left to heal on [_day].
  int _base = 0;
  int _bestStreak = 0;

  /// How many outfits the best streak has earned.
  int get outfits => outfitDays.where((days) => _bestStreak >= days).length;

  /// 0 fine, 1 hungry, 2 sad, 3 dirty and very sad.
  int get neglect => _loaded ? neglectOn(_dayOf(readingDay())) : 0;

  /// The day itself is not over, so it does not count as missed yet.
  @visibleForTesting
  int neglectOn(int day) => math.max(
      _base,
      switch (day - _day - 1) {
        <= 0 => 0,
        1 => 1,
        2 || 3 => 2,
        _ => 3,
      });

  @visibleForTesting
  void goalMet(int day) {
    if (day <= _day) return;
    _base = math.max(0, neglectOn(day) - 1);
    _day = day;
  }

  @visibleForTesting
  void startOn(int day) {
    _day = day;
    _base = _bestStreak = 0;
  }

  static int _dayOf(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day)
          .difference(DateTime.utc(2026))
          .inDays;

  /// Safe to call often.
  Future<void> refresh() async {
    try {
      final user = await _userId();
      if (!_loaded || user != _user) {
        final saved = await AppPrefs.getBuddyCare();
        startOn(_dayOf(readingDay()));
        if (saved != null) {
          final json = jsonDecode(saved) as Map<String, dynamic>;
          if (json['user'] == user) {
            _day = json['day'] as int;
            _base = json['base'] as int;
            _bestStreak = json['best'] as int;
          }
        }
        _user = user;
        _loaded = true;
        await _save();
      }
      await DailyReadingGoalService.instance.load();
      if (!_listening) {
        _listening = true;
        DailyReadingGoalService.instance.addListener(_sync);
        StreakService.instance.addListener(_sync);
      }
      _sync();
      notifyListeners(); // a new day may have begun
    } catch (error) {
      debugPrint('BuddyCare refresh failed: $error');
    }
  }

  void _sync() {
    final before = (_day, _base, _bestStreak);
    // Reading done on another phone counts as well.
    for (final day in StreakService.instance.overview?.week ?? const []) {
      if (day.goalMet) goalMet(_dayOf(day.date));
    }
    if (DailyReadingGoalService.instance.completed) {
      goalMet(_dayOf(readingDay()));
    }
    _bestStreak = math.max(_bestStreak, StreakService.instance.bestStreak);
    if (before == (_day, _base, _bestStreak)) return;
    _save();
    notifyListeners();
  }

  Future<void> _save() => AppPrefs.setBuddyCare(jsonEncode(
      {'user': _user, 'day': _day, 'base': _base, 'best': _bestStreak}));
}
