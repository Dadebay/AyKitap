import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bookmark.dart';

/// Persists every book's bookmarks (TZ §12.1) in one list, so the reader can
/// show just the open book's marks while the profile lists them all. Same
/// singleton + SharedPreferences shape as [NotesStore].
class BookmarksStore extends ChangeNotifier {
  BookmarksStore._();
  static final instance = BookmarksStore._();

  static const _kKey = 'reading_bookmarks_v1';

  List<Bookmark> _bookmarks = [];
  bool _loaded = false;

  /// Every bookmark, newest first.
  List<Bookmark> get all {
    final sorted = [..._bookmarks]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(sorted);
  }

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kKey);
    if (raw != null) {
      final decoded = jsonDecode(raw) as List;
      _bookmarks = decoded
          .map((e) => Bookmark.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    _loaded = true;
    notifyListeners();
  }

  /// One book's bookmarks, ordered by position in the book so the reader's
  /// list reads top-to-bottom like the book does.
  List<Bookmark> forBook(int bookId) {
    final list = _bookmarks.where((b) => b.bookId == bookId).toList()
      ..sort((a, b) => a.progress.compareTo(b.progress));
    return List.unmodifiable(list);
  }

  /// [endCfi] is where the visible EPUB page ends: a mark anywhere on the page
  /// counts, since a new font size or screen starts pages at other places.
  bool isBookmarked(int bookId, String cfi, {String? endCfi}) =>
      _bookmarks.any((b) => _isOnPage(b, bookId, cfi, endCfi));

  static bool _isOnPage(
          Bookmark b, int bookId, String cfi, String? endCfi) =>
      b.bookId == bookId &&
      (b.cfi == cfi ||
          (endCfi != null &&
              compareCfi(b.cfi, cfi) >= 0 &&
              compareCfi(b.cfi, endCfi) <= 0));

  /// Order of two EPUB positions such as `epubcfi(/6/10!/4/2[id]/1:33)`.
  @visibleForTesting
  static int compareCfi(String a, String b) {
    List<int> steps(String cfi) => RegExp(r'\d+')
        .allMatches(cfi.replaceAll(RegExp(r'\[[^\]]*\]'), ''))
        .map((m) => int.parse(m[0]!))
        .toList();
    final x = steps(a), y = steps(b);
    for (var i = 0; i < x.length && i < y.length; i++) {
      if (x[i] != y[i]) return x[i].compareTo(y[i]);
    }
    return x.length.compareTo(y.length);
  }

  /// Adds the page if it isn't marked yet, removes it if it is. Returns true
  /// when a bookmark was added.
  Future<bool> toggle({
    required int bookId,
    required String bookTitle,
    required String cfi,
    required String chapterTitle,
    required double progress,
    String? endCfi,
  }) async {
    if (cfi.isEmpty) return false;
    if (isBookmarked(bookId, cfi, endCfi: endCfi)) {
      _bookmarks.removeWhere((b) => _isOnPage(b, bookId, cfi, endCfi));
      await _persist();
      notifyListeners();
      return false;
    }
    _bookmarks.add(Bookmark(
      id: '${bookId}_${DateTime.now().microsecondsSinceEpoch}',
      bookId: bookId,
      bookTitle: bookTitle,
      cfi: cfi,
      chapterTitle: chapterTitle,
      progress: progress,
      createdAt: DateTime.now(),
    ));
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> remove(String id) async {
    _bookmarks.removeWhere((b) => b.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kKey, jsonEncode(_bookmarks.map((b) => b.toJson()).toList()));
  }
}
