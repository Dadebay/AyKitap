import 'package:uuid/uuid.dart';

/// Immutable persisted payload. A retry must reuse both this ID and JSON.
class ReadingEvent {
  const ReadingEvent(
      {required this.id,
      required this.startedAt,
      required this.endedAt,
      required this.seconds,
      this.pages = 0,
      this.bookId});
  factory ReadingEvent.create(
          {required DateTime startedAt,
          required DateTime endedAt,
          required int seconds,
          int pages = 0,
          int? bookId}) =>
      ReadingEvent(
          id: const Uuid().v4(),
          startedAt: startedAt.toUtc(),
          endedAt: endedAt.toUtc(),
          seconds: seconds,
          pages: pages,
          bookId: bookId != null && bookId > 0 ? bookId : null);
  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final int seconds;
  final int pages;
  final int? bookId;
  Map<String, dynamic> toJson() => {
        'event_id': id,
        'started_at': startedAt.toUtc().toIso8601String(),
        'ended_at': endedAt.toUtc().toIso8601String(),
        'seconds': seconds,
        if (pages > 0) 'pages': pages,
        if (bookId != null && bookId! > 0) 'book_id': bookId,
      };
  factory ReadingEvent.fromJson(Map<String, dynamic> json) => ReadingEvent(
        id: json['event_id'] as String,
        startedAt: DateTime.parse(json['started_at'] as String),
        endedAt: DateTime.parse(json['ended_at'] as String),
        seconds: json['seconds'] as int,
        pages: json['pages'] as int? ?? 0,
        bookId: json['book_id'] as int?,
      );
}
