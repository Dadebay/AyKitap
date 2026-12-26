part of 'streak_service.dart';

/// Keep all views of a confirmed report in sync, even if the first overview
/// request failed. Streak counts and goal completion always come from the API.
extension _StreakServiceState on StreakService {
  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _monthKey(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}';

  StreakOverview _overviewWithReport(
      StreakOverview? current, StreakReportResult result) {
    final today = result.today;
    final oldDay = current?.today;
    final previous =
        oldDay != null && _sameDay(oldDay.date, today.date) ? oldDay : null;
    final changed =
        result.days.where((d) => !_sameDay(d.date, today.date)).toList();
    StreakDay? previousDay(StreakDay day) =>
        current?.week.where((d) => _sameDay(d.date, day.date)).firstOrNull ??
        _history.where((d) => _sameDay(d.date, day.date)).firstOrNull;
    StreakMonthSummary month(DateTime date) {
      final key = _monthKey(date);
      final base = current?.thisMonth.month == key
          ? current!.thisMonth
          : current?.lastMonth.month == key
              ? current!.lastMonth
              : StreakMonthSummary(
                  month: key, pages: 0, minutes: 0, daysMet: 0);
      var seconds = base.seconds ?? base.minutes * 60;
      var pages = base.pages;
      var daysMet = base.daysMet;
      if (key == _monthKey(today.date)) {
        seconds += today.seconds - (previous?.seconds ?? 0);
        pages += today.pages - (previous?.pages ?? 0);
        daysMet +=
            (today.goalMet ? 1 : 0) - (previous?.goalMet == true ? 1 : 0);
      }
      for (final day in changed.where((d) => _monthKey(d.date) == key)) {
        final old = previousDay(day);
        if (old == null) {
          continue; // Full GET supplies unknown historical baselines.
        }
        seconds += day.seconds - old.seconds;
        pages += day.pages - old.pages;
        daysMet += (day.goalMet ? 1 : 0) - (old.goalMet ? 1 : 0);
      }
      return StreakMonthSummary(
          month: key,
          seconds: seconds,
          pages: pages,
          minutes: seconds ~/ 60,
          daysMet: daysMet);
    }

    return StreakOverview(
      currentStreak: result.currentStreak,
      bestStreak: result.bestStreak,
      goalMinMinutes: current?.goalMinMinutes ?? 15,
      backfillDays: result.backfillDays,
      today: today,
      week: _mergeToday(current?.week ?? const [], today).map((entry) {
        final day =
            changed.where((d) => _sameDay(d.date, entry.date)).firstOrNull;
        return day == null
            ? entry
            : StreakWeekDay(
                weekday: entry.weekday,
                date: day.date,
                seconds: day.seconds,
                minutes: day.minutes,
                pages: day.pages,
                goalMet: day.goalMet);
      }).toList(),
      thisMonth: month(today.date),
      lastMonth: month(DateTime(today.date.year, today.date.month - 1)),
      rewardRules: current?.rewardRules ?? const [],
    );
  }

  void _updateHistoryDay(StreakDay day, {bool insert = true}) {
    final index = _history.indexWhere((d) => _sameDay(d.date, day.date));
    if (index >= 0) {
      _history[index] = day;
    } else if (insert) {
      _history.add(day);
    }
    _history.sort((a, b) => b.date.compareTo(a.date));
  }
}
