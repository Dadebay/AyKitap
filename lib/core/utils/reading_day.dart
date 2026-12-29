/// Reading reports use the server's Ashgabat calendar day (UTC+05:00),
/// independent of the phone's timezone. Keep local goals/page dedup in sync.
DateTime readingDay([DateTime? instant]) {
  final date =
      (instant ?? DateTime.now()).toUtc().add(const Duration(hours: 5));
  return DateTime.utc(date.year, date.month, date.day);
}

String readingDayKey([DateTime? instant]) =>
    readingDay(instant).toIso8601String().substring(0, 10);
