part of 'reader_provider.dart';

/// Local (`SharedPreferences`) and server (`ReadingProgressReporter`/
/// `LastReadBookStore`) progress persistence, plus [saveAndClose] and the
/// state reset it triggers when a reader screen is popped.
extension ReaderProviderPersistence on ReaderProvider {
  /// CFI the book was at when it was last closed, read once in `initialize`
  /// and handed to `EpubViewer.initialCfi` so the WebView opens directly at
  /// that spot — see [onEpubLoaded] for why this replaced the old
  /// progress-percentage jump.
  String get savedCfi => _savedCfi;

  /// A previously-saved `book.locations.save()` JSON blob (see
  /// [onLocationsGenerated]), read once in `initialize` and handed to
  /// `EpubViewer.initialLocations`. Lets the WebView skip epub.js's
  /// multi-second `book.locations.generate()` scan — without it, the page
  /// count and progress bar sat at 0 for the first few seconds of *every*
  /// open of the same book, not just the first.
  String? get savedLocationsJson => _savedLocationsJson;

  /// Queued rather than skipped while another save is running: the last page
  /// before closing is the one that matters most.
  Future<void> _saveProgress() =>
      _saveQueue = _saveQueue.then((_) => _writeProgress());

  Future<void> _writeProgress() async {
    // Before the saved position is read, or while the book is still finding
    // it, what is on disk is better than what is in memory.
    if (_bookId == null || !_initialized || _restoringPosition) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('book_${_bookId}_progress', _progress);
      await prefs.setInt('book_${_bookId}_page', _currentPage);
      await LastReadBookStore.instance.updatePage(
        bookId: _bookId!,
        // EPUB pages count from 1; the store counts from 0, like PDF and CBZ.
        page: _currentPage > 0 ? _currentPage - 1 : 0,
        pageCount: _totalPages,
      );
      if (_currentCfi.isNotEmpty) {
        await prefs.setString('book_${_bookId}_cfi', _currentCfi);
      }
      // Same debounce as the local save, so the server sees the position the
      // user actually settled on rather than every intermediate relocation.
      final catalogueBookId = _catalogueBookId;
      if (catalogueBookId != null) {
        ReadingProgressReporter.instance
            .report(bookId: catalogueBookId, fraction: _progress);
      }
      log('💾 Progress saved: ${(_progress * 100).toStringAsFixed(1)}%');
    } catch (e) {
      log('❌ Save progress error: $e');
    }
  }

  Future<void> saveAndClose() async {
    _openAttempt++;
    _saveTimer?.cancel();
    _flushStreakResidual();
    _loadTimeoutTimer?.cancel();
    // Hand the screen brightness back to the system on the way out.
    await _releaseBrightness();
    await _saveProgress();
    _reset();
  }

  void _reset() {
    // Clear the report throttle too: reopening this book should re-sync its
    // position on the first save rather than being de-duped against what a
    // previous session already sent.
    if (_catalogueBookId != null) {
      ReadingProgressReporter.instance.forget(_catalogueBookId!);
    }
    _currentPage = 0;
    _totalPages = 0;
    _lastRelocationAt = null;
    _restoringPosition = false;
    _restoreTargetProgress = 0.0;
    _progress = 0.0;
    _progressMeasured = false;
    // Back to "nothing read off disk yet", so a provider reused for the next
    // book doesn't hand the viewer the previous book's saved position.
    _initialized = false;
    _isLoading = true;
    _showControls = true;
    _selectedText = '';
    _selectedCfi = null;
    _selectionRect = null;
    _chapters = [];
    _currentSpineIndex = null;
    _catalogueBookId = null;
    _notify();
    _updateProgressSnapshot();
  }
}
