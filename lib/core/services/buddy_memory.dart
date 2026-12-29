import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/library_book.dart';
import 'app_prefs.dart';
import 'auth_session.dart';
import 'book_list_api_service.dart';
import 'book_recommendation_service.dart';
import 'buddy_book_service.dart';
import 'last_read_book_store.dart';

/// A book the buddy recommends, and the reader's own book that led to it.
class BuddyPick {
  const BuddyPick(this.book, {this.because});
  final LibraryBook book;
  final String? because;
}

/// What the buddy knows about its reader: the name, the books they liked, the
/// one they are in the middle of, and what it has already recommended.
///
/// Nothing new is collected: all of it is data the app already shows elsewhere.
class BuddyMemory {
  BuddyMemory({
    Future<int?> Function()? userId,
    Future<String?> Function()? readerName,
    Future<List<LibraryBook>> Function()? likedBooks,
    Future<LibraryBook?> Function(int bookId, Set<int> exclude)? similarTo,
  })  : _userId = userId ?? AuthSession.getUserId,
        _readerName = readerName ?? AuthSession.getName,
        _likedBooks =
            likedBooks ?? (() => BookListApiService.listBooks(wantsTo: true)),
        _similarTo = similarTo ??
            ((id, exclude) => BookRecommendationService.instance
                .suggest(id, exclude: exclude));

  static final instance = BuddyMemory();

  final Future<int?> Function() _userId;
  final Future<String?> Function() _readerName;
  final Future<List<LibraryBook>> Function() _likedBooks;
  final Future<LibraryBook?> Function(int, Set<int>) _similarTo;

  /// First name only; null until the reader has set one.
  String? name;
  List<LibraryBook> liked = const [];
  LastReadBook? reading;

  int? _user;
  bool _likedLoaded = false;
  bool _busy = false;
  int? _pickDay;
  BuddyPick? _pick;

  /// Today's recommendation: one like the reader's own books when there is
  /// one, otherwise a book from Home.
  BuddyPick? get today {
    final pick = _pick;
    if (pick != null && _pickDay == buddyDay()) return pick;
    final book = buddyBookOfTheDay();
    return book == null ? null : BuddyPick(book);
  }

  /// Safe to call often: only the first call of a day, a changed account or
  /// [likesChanged] reaches the network. Failures leave what was known.
  Future<void> refresh({bool likesChanged = false}) async {
    if (likesChanged) _likedLoaded = false;
    if (_busy) return;
    _busy = true;
    try {
      final user = await _userId();
      if (user != _user) {
        // Another reader: nothing of the previous one may show through.
        _user = user;
        _likedLoaded = false;
        liked = const [];
        _pick = null;
        _pickDay = null;
      }
      final fullName = (await _readerName())?.trim() ?? '';
      name = fullName.isEmpty ? null : fullName.split(RegExp(r'\s+')).first;
      await LastReadBookStore.instance.load();
      reading = LastReadBookStore.instance.book;
      if (user != null && !_likedLoaded) {
        liked = await _likedBooks();
        _likedLoaded = true;
      }
      if (_pickDay != buddyDay()) await _choose();
    } catch (error) {
      debugPrint('BuddyMemory refresh failed: $error');
    } finally {
      _busy = false;
    }
  }

  Future<void> _choose() async {
    final day = buddyDay();
    final saved = await AppPrefs.getBuddyMemory();
    var recommended = <int>[];
    if (saved != null) {
      final json = jsonDecode(saved) as Map<String, dynamic>;
      if (json['user'] == _user) {
        recommended = (json['recommended'] as List).cast<int>();
        if (json['day'] == day) {
          _pick = BuddyPick(
              LibraryBook.fromJson(json['book'] as Map<String, dynamic>),
              because: json['because'] as String);
          _pickDay = day;
          return;
        }
      }
    }
    // A different liked book leads the way each day; without any, the one
    // being read does.
    final seeds = [
      for (var i = 0; i < math.min(3, liked.length); i++)
        (
          liked[(day + i) % liked.length].id,
          liked[(day + i) % liked.length].name
        ),
      if (liked.isEmpty && reading != null) (reading!.bookId, reading!.title),
    ];
    final exclude = {...recommended, for (final book in liked) book.id};
    for (final (id, title) in seeds) {
      final book = await _similarTo(id, exclude);
      if (book == null) continue;
      _pick = BuddyPick(book, because: title);
      _pickDay = day;
      recommended = [...recommended, book.id];
      await AppPrefs.setBuddyMemory(jsonEncode({
        'user': _user,
        'day': day,
        'book': book.toJson(),
        'because': title,
        // Enough for half a year without a repeat.
        'recommended':
            recommended.skip(math.max(0, recommended.length - 180)).toList(),
      }));
      return;
    }
  }
}
