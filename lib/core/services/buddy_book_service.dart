import 'dart:math' as math;

import '../models/library_book.dart';
import 'home_data_service.dart';

/// The one book the buddy recommends today, out of what Home already loaded.
///
/// The same all day, and every book gets its turn before one comes back.
LibraryBook? buddyBookOfTheDay({DateTime? now, HomeDataService? home}) {
  final books = {
    for (final collection
        in (home ?? HomeDataService.instance).collections ?? const [])
      for (final LibraryBook book in collection.books)
        if (!book.isFinished) book.id: book,
  };
  if (books.isEmpty) return null;
  final ids = books.keys.toList()
    ..sort()
    ..shuffle(math.Random(7));
  return books[ids[buddyDay(now) % ids.length]];
}

/// The reader's own calendar day, as a running number.
int buddyDay([DateTime? now]) {
  final today = now ?? DateTime.now();
  return DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(2026))
      .inDays;
}
