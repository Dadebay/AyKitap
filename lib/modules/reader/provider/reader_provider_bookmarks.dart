part of 'reader_provider.dart';

/// Bookmarks (TZ §12.1) and in-book search (TZ §12.3). Bookmarks are held in
/// the app-wide [BookmarksStore] rather than locally, so the profile can
/// list every book's marks while the reader shows only this book's.
extension ReaderProviderBookmarks on ReaderProvider {
  List<Bookmark> get bookmarks =>
      BookmarksStore.instance.forBook(_bookId ?? -1);

  bool get isCurrentPageBookmarked =>
      _bookId != null &&
      _currentCfi.isNotEmpty &&
      BookmarksStore.instance.isBookmarked(_bookId!, _currentCfi,
          endCfi: _currentEndCfi);

  /// Toggles a bookmark at the current reading position (CFI). Returns true
  /// if a bookmark was added, false if one was removed.
  Future<bool> toggleBookmark() async {
    if (_bookId == null || _currentCfi.isEmpty) return false;
    final added = await BookmarksStore.instance.toggle(
      bookId: _bookId!,
      bookTitle: _bookTitle,
      cfi: _currentCfi,
      endCfi: _currentEndCfi,
      chapterTitle: currentChapterTitle ?? '',
      progress: _progress,
    );
    _notify();
    // The top bar's bookmark icon reads isBookmarked off the progress
    // snapshot (see _updateProgressSnapshot), not the ambient notifyListeners
    // — republish it so toggling still updates that icon live.
    _updateProgressSnapshot();
    return added;
  }

  Future<void> removeBookmark(String id) async {
    await BookmarksStore.instance.remove(id);
    _notify();
    _updateProgressSnapshot();
  }

  void goToBookmark(String cfi) => epubController.display(cfi: cfi);

  Future<List<EpubSearchResult>> search(String query) async {
    if (query.trim().isEmpty) return const [];
    return epubController.search(query: query.trim());
  }
}
