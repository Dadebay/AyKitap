part of 'streak_service.dart';

/// History pagination and serialized reading reports. Reward/account refresh
/// does not depend on having a visible dialog or a widget BuildContext.
extension _StreakServiceReporting on StreakService {
  Future<void> _loadHistoryPage({bool reset = false}) async {
    if (_historyLoading) return;
    _historyLoading = true;
    // `loadHistory()` is called straight from `StreakScreen.initState`, so
    // this first notify can land synchronously inside that widget's build
    // pass — before anything has yielded to the event loop — and trip
    // Provider's "setState() called during build" for any ancestor already
    // listening. Deferring to a microtask keeps the loading spinner but
    // pushes the notification past the current build.
    scheduleMicrotask(_notify);
    try {
      final revision = _reportRevision;
      final session = _sessionRevision;
      final result =
          await StreakApiService.getHistory(page: reset ? 1 : _historyPage + 1);
      if (session != _sessionRevision) return;
      final latestDay = _overview?.today;
      if (reset) _history.clear();
      for (final item in result.items) {
        final day = revision != _reportRevision &&
                latestDay != null &&
                _sameDay(item.date, latestDay.date)
            ? latestDay
            : item;
        _updateHistoryDay(day);
      }
      if (revision != _reportRevision && latestDay != null) {
        _updateHistoryDay(latestDay);
      }
      _historyPage = result.page;
      _historyHasMore = result.hasMore;
    } on ApiException {
      // Leave whatever's already loaded — "Daha fazla" just stays tappable
      // so the user can retry.
    } finally {
      _historyLoading = false;
      _notify();
    }
  }

  Future<void> _report({required int seconds, int? bookId}) async {
    await _restorePending();
    if (seconds > 0) _pendingSeconds += seconds;
    if (bookId != null) _pendingBookId = bookId;
    if (_pendingSeconds <= 0) return;
    // On disk before the request, not after: the app can be killed during
    // it, and reading that made it into the buffer must survive that.
    await _savePending();

    // One request at a time. Each request sends the whole buffer, so two in
    // flight (the 60s tick + a connectivity retry, or a tick + the
    // pause/close flush) would both carry the same seconds and the server
    // would count them twice. Whatever arrives while one is in flight stays
    // in the buffer and is sent by the follow-up below.
    if (_reportInFlight) return;
    _reportInFlight = true;
    final session = _sessionRevision;
    try {
      while (_pendingSeconds > 0) {
        final sendSeconds = _pendingSeconds.clamp(1, 86400);
        final sendPages = _pendingPages.clamp(0, 10000);
        final StreakReportResult result;
        try {
          result = await StreakApiService.report(
              seconds: sendSeconds,
              pages: sendPages > 0 ? sendPages : null,
              bookId: _pendingBookId);
        } on ApiException {
          // Offline or a server error: leave the buffer as it is — the next
          // successful call sends the running total, and it is already on
          // disk, so closing the app doesn't lose it. [_watchConnectivity]
          // retries as soon as there is a connection again.
          return;
        }
        // Subtract what was sent rather than zeroing: seconds/pages that
        // were added while the request was in flight are not on the server
        // yet, and `= 0` used to throw them away (reading that "didn't
        // record").
        if (session != _sessionRevision) return;
        _pendingSeconds -= sendSeconds;
        _pendingPages -= sendPages;
        await _savePending();
        _applyReport(result);
        _notify();
        unawaited(HomeScreenWidgetService.syncStreak(
          streak: currentStreak,
          bestStreak: bestStreak,
          todayPages: todayPages,
          goalMinutes: goalMinMinutes,
          weekRead: weekRead,
        ));
        if (result.rewards.isNotEmpty) unawaited(_showRewards(result.rewards));
      }
    } finally {
      _reportInFlight = false;
    }
  }

  /// Folds a report's response into [_overview] without a full `/streaks/me`
  /// refetch — swaps in the fresh `today`/streak counts and the matching
  /// day of `week`.
  void _applyReport(StreakReportResult result) {
    final current = _overview;
    final completedNow = result.today.goalMet &&
        (current == null ||
            !_sameDay(current.today.date, result.today.date) ||
            !current.today.goalMet);
    _reportRevision++;
    _latestReportedDays = result.days;
    _overview = _overviewWithReport(current, result);
    _updateHistoryDay(result.today);
    unawaited(_syncGoalFromServer());
    if (completedNow) {
      unawaited(AnalyticsService.instance.logReadingGoalCompleted(
        pages: result.today.pages,
        minutes: result.today.minutes,
        streak: result.currentStreak,
      ));
      final overlay = rootNavigatorKey.currentState?.overlay;
      if (overlay != null) {
        StreakGoalCelebration.show(
          overlay,
          minutes: result.today.minutes,
          pages: result.today.pages,
        );
      }
    }
  }

  List<StreakWeekDay> _mergeToday(List<StreakWeekDay> week, StreakDay today) {
    final monday = DateTime(today.date.year, today.date.month, today.date.day)
        .subtract(Duration(days: today.date.weekday - 1));
    return List.generate(7, (i) {
      final date = monday.add(Duration(days: i));
      if (!_sameDay(date, today.date)) {
        return week.where((d) => _sameDay(d.date, date)).firstOrNull ??
            StreakWeekDay(
                weekday: i + 1,
                date: date,
                seconds: 0,
                minutes: 0,
                pages: 0,
                goalMet: false);
      }
      return StreakWeekDay(
          weekday: i + 1,
          date: date,
          seconds: today.seconds,
          minutes: today.minutes,
          pages: today.pages,
          goalMet: today.goalMet);
    }).toList();
  }

  Future<void> _showRewards(List<StreakReward> rewards) async {
    // A reward also bumps the server-side balance/subscription — pick that
    // up so it's already current by the time the dialog's CTA closes.
    unawaited(AccountService.instance.refresh());
    for (final reward in rewards) {
      final context = rootNavigatorKey.currentState?.overlay?.context;
      if (context == null) return;
      await StreakRewardDialog.show(context, reward);
    }
  }
}
