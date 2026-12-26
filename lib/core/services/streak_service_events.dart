part of 'streak_service.dart';

extension _StreakServiceEvents on StreakService {
  Future<String> _eventOwner() async =>
      (await AuthSession.getUserId())?.toString() ?? 'unassigned';

  Future<void> _syncEvents() async {
    final owner = await _eventOwner();
    final session = _sessionRevision;
    while (true) {
      if (session != _sessionRevision || await _eventOwner() != owner) return;
      final events = await _eventQueue.pending(owner);
      if (events.isEmpty) return;
      final Map<String, dynamic> data;
      try {
        data = await StreakApiService.reportBatch(events);
      } on ApiException {
        return; // No per-event acknowledgement: retain every immutable payload.
      }
      final result = StreakReportResult.fromJson(data);
      final sentIds = events.map((e) => e.id).toSet();
      final acknowledged = <String>{};
      for (final raw in data['results'] as List? ?? const []) {
        final item = Map<String, dynamic>.from(raw as Map);
        final id = item['event_id'];
        if (id is! String || !sentIds.contains(id)) continue;
        if (const {'accepted', 'duplicate', 'conflict', 'rejected'}
            .contains(item['status'])) {
          acknowledged.add(id);
          if (item['status'] == 'rejected' || item['status'] == 'conflict') {
            debugPrint('Reading event ${item['status']}: ${item['reason']}');
          }
        }
      }
      if (acknowledged.isEmpty) {
        return; // Incomplete/unknown response: no retry loop.
      }
      await _eventQueue.acknowledge(owner, acknowledged);
      if (session != _sessionRevision || await _eventOwner() != owner) return;
      _applyReport(result);
      for (final day in result.days) {
        _updateHistoryDay(day);
      }
      _loaded = false;
      _notify();
      if (result.rewards.isNotEmpty) unawaited(_showRewards(result.rewards));
      // A backfill can repair a different week/month and historical best.
      // Fetch exact aggregates (including seconds) rather than estimating them.
      await refresh();
      if (acknowledged.length < events.length) return;
    }
  }
}
