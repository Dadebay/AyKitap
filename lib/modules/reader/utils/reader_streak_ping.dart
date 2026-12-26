import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/models/reading_event.dart';
import '../../../core/services/daily_reading_goal_service.dart';
import '../../../core/services/streak_service.dart';
import 'read_pages_today.dart';

/// Shared foreground reading clock for EPUB, PDF and CBZ. Loading a book
/// does not count: the clock starts with the first visible page.
class ReaderStreakPing {
  ReaderStreakPing({
    this.pageDwell = const Duration(seconds: 10),
    Stopwatch? stopwatch,
    DateTime Function()? now,
  })  : _stopwatch = stopwatch ?? Stopwatch(),
        _now = now ?? DateTime.now;

  static const _interval = Duration(seconds: 60);
  final Duration pageDwell;
  final Stopwatch _stopwatch;
  int _reportedSeconds = 0;
  final DateTime Function() _now;
  DateTime? _intervalStart;
  int _intervalStartMicros = 0;
  int _pendingPages = 0;
  Future<void> _eventWrites = Future.value();
  Timer? _timer;
  Timer? _dwellTimer;
  int? _dwellPage;
  int? _dwellBook;
  int? _catalogueBookId;
  String? _dwellLocation;
  bool _paused = true;
  Future<void> _pageWrites = Future.value();

  /// Resume without resetting unreported time. Lifecycle notifications can
  /// arrive more than once, and sub-second bursts must survive pause/resume.
  void start() {
    if (!_paused) return;
    _paused = false;
    _resumeWhenReadable();
    _armDwell();
  }

  void _resumeWhenReadable() {
    if (_paused || _dwellPage == null || _stopwatch.isRunning) return;
    _intervalStart = _now().toUtc();
    _intervalStartMicros = _stopwatch.elapsed.inMicroseconds;
    _stopwatch.start();
    _timer = Timer.periodic(_interval, (_) => _reportElapsed());
  }

  /// Bank exactly the same measured seconds for the home goal and server
  /// streak. Keep the stopwatch's fractional remainder across all flushes.
  void _reportElapsed() {
    final elapsed = _stopwatch.elapsed;
    final total = elapsed.inSeconds;
    final seconds = total - _reportedSeconds;
    _reportedSeconds = total;
    if (seconds <= 0) return;
    unawaited(DailyReadingGoalService.instance.record(seconds));
    final startedAt = _intervalStart!;
    final endedAt = startedAt.add(
        Duration(microseconds: elapsed.inMicroseconds - _intervalStartMicros));
    _intervalStart = endedAt;
    _intervalStartMicros = elapsed.inMicroseconds;
    final pagesReady = _pageWrites;
    final bookId = _catalogueBookId;
    _eventWrites = _eventWrites.then((_) async {
      await pagesReady;
      final pages = _pendingPages;
      _pendingPages = 0;
      await StreakService.instance.recordReadingEvent(ReadingEvent.create(
          startedAt: startedAt,
          endedAt: endedAt,
          seconds: seconds,
          pages: pages,
          bookId: bookId));
    }).catchError((Object error, StackTrace stack) {
      debugPrint('Reading event persistence failed: $error');
    });
  }

  /// Safe on both save-and-close and dispose: the second call banks zero.
  void flushResidual() {
    _paused = true;
    _dwellTimer?.cancel();
    _timer?.cancel();
    _stopwatch.stop();
    _reportElapsed();
  }

  /// Forget a page that failed to render; resuming the app must not start
  /// timing an error screen.
  void clearPage() {
    flushResidual();
    _dwellPage = null;
    _dwellBook = null;
    _catalogueBookId = null;
    _dwellLocation = null;
  }

  /// Count a page only after uninterrupted dwell, once per book/day.
  /// EPUB supplies its visible start CFI because its displayed page number
  /// is an estimate and can be shared by multiple distinct screens.
  void onPage(int page,
      {required int bookKey, String? locationKey, int? catalogueBookId}) {
    if (page < 0 && (locationKey == null || locationKey.isEmpty)) return;
    _catalogueBookId = catalogueBookId;
    final samePage = locationKey != null
        ? _dwellLocation == locationKey
        : _dwellLocation == null && _dwellPage == page;
    if (_dwellBook == bookKey && samePage) return;
    _dwellPage = page;
    _dwellBook = bookKey;
    _dwellLocation = locationKey;
    _resumeWhenReadable();
    _armDwell();
  }

  void _armDwell() {
    _dwellTimer?.cancel();
    final page = _dwellPage;
    final book = _dwellBook;
    final location = _dwellLocation;
    if (_paused || page == null || book == null) return;
    _dwellTimer = Timer(pageDwell, () {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _pageWrites = _pageWrites.then((_) async {
        if (await ReadPagesToday.markIfNew(book, page, locationKey: location)) {
          _pendingPages++;
        }
      }).catchError((Object error, StackTrace stack) {
        // A failed local page save must not block all subsequent time pings.
        debugPrint('Reading page persistence failed: $error');
      });
    });
  }
}
