import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/reading_day.dart';

/// Which pages of a book have already been counted as read *today*, so going
/// back and re-reading (or reopening the book) never counts a page twice in
/// one day. Stored per book as `yyyymmdd|p1,p2,...`; a new day starts empty,
/// so old days never pile up.
class ReadPagesToday {
  ReadPagesToday._();

  static final Map<int, ({String day, Set<String> pages})> _cache = {};
  static Future<void> _write = Future.value();

  static String _today() {
    return readingDayKey().replaceAll('-', '');
  }

  /// True the first time [page] of [bookId] is seen today (and records it).
  static Future<bool> markIfNew(int bookId, int page, {String? locationKey}) {
    // Serialize the initial preferences read as well as writes. Concurrent
    // callbacks used to create separate sets and count the same page twice.
    final result = _write.then((_) => _mark(bookId, page, locationKey));
    _write = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  static Future<bool> _mark(int bookId, int page, String? locationKey) async {
    final day = _today();
    final identity = locationKey == null
        ? '$page'
        : 'cfi:${sha256.convert(utf8.encode(locationKey))}';
    var entry = _cache[bookId];
    SharedPreferences? prefs;
    if (entry == null || entry.day != day) {
      prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(bookId));
      final parts = raw?.split('|');
      if (parts != null && parts.length == 2 && parts[0] == day) {
        entry = (
          day: day,
          pages: parts[1].split(',').where((p) => p.isNotEmpty).toSet(),
        );
      } else {
        entry = (day: day, pages: <String>{});
      }
      _cache[bookId] = entry;
    }
    if (!entry.pages.add(identity)) return false;
    prefs ??= await SharedPreferences.getInstance();
    await prefs.setString(_key(bookId), '$day|${entry.pages.join(',')}');
    return true;
  }

  static String _key(int bookId) => 'read_pages_today_v1_$bookId';

  @visibleForTesting
  static void resetForTest() {
    _cache.clear();
    _write = Future.value();
  }
}
