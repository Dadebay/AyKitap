import 'dart:async';
import 'dart:developer' as developer;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:sakura_epub/sakura_epub.dart';
import 'package:sakura_epub/src/utils.dart';

class EpubController {
  /// Maximum number of hits [search] will return. Mirrors SEARCH_MAX_RESULTS
  /// in epubView.js — keep the two in step.
  static const int searchResultLimit = 200;

  InAppWebViewController? webViewController;

  final Map<String, String> _openingDiagnostics = {};

  /// Technical opening state only: never store book text or private paths.
  String get openingDiagnostics => _openingDiagnostics.entries
      .map((entry) => '${entry.key}=${entry.value}')
      .join('; ');

  void recordOpeningDiagnostic(String key, String value) {
    _openingDiagnostics[key] = value;
  }

  ///List of chapters from epub
  List<EpubChapter> _chapters = [];

  int _searchRequestId = 0;
  int _currentLocationRequestId = 0;

  int get activeSearchRequestId => _searchRequestId;
  int get activeLocationRequestId => _currentLocationRequestId;

  /// Whether epub.js has finished loadBook() and the `rendition` object every
  /// command below depends on actually exists. Set by [markBookLoaded], which
  /// EpubViewer calls from its "displayed" JS handler.
  bool _bookLoaded = false;
  bool get isBookLoaded => _bookLoaded;

  /// Called once epub.js's "displayed" event fires. Commands issued before
  /// this — e.g. from a settings sheet reachable while the book is still
  /// loading — reach a JS `rendition` that doesn't exist yet and silently do
  /// nothing; see [checkEpubLoaded].
  void markBookLoaded() {
    _bookLoaded = true;
  }

  void setWebViewController(InAppWebViewController controller) {
    _openingDiagnostics.clear();
    _bookLoaded = false;
    webViewController = controller;
  }

  void _cancelIfPending<T>(Completer<T> completer, String reason) {
    if (!completer.isCompleted) {
      // These completers are also created eagerly as field initializers, so the
      // one being cancelled may never have been awaited. Erroring a future with
      // no listener escapes to the zone and kills the app, so mark it handled
      // first — a real awaiter still receives the error.
      completer.future.ignore();
      completer.completeError(StateError(reason));
    }
  }

  ///Move epub view to specific area using Cfi string, XPath/XPointer, or chapter href
  void display({
    ///Cfi String, XPath/XPointer string, or chapter href of the desired location
    ///If the string starts with '/', it will be treated as XPath/XPointer
    required String cfi,
  }) {
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(
      functionBody: 'toCfi(cfi)',
      arguments: {'cfi': cfi},
    );
  }

  ///Moves to next page in epub view
  void next() {
    checkEpubLoaded();
    webViewController?.evaluateJavascript(source: 'next()');
  }

  ///Moves to previous page in epub view
  void prev() {
    checkEpubLoaded();
    webViewController?.evaluateJavascript(source: 'previous()');
  }

  /// Quickly moves through a sample of pages, then lands at the exact TOC
  /// boundary. The WebView performs the move so it can stop before crossing
  /// the chapter even when multiple TOC entries share one spine file.
  void rushToChapter({
    required String target,
    required String tocHref,
    required int direction,
  }) {
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(
      functionBody: 'rushToChapter(target, tocHref, direction)',
      arguments: {
        'target': target,
        'tocHref': tocHref,
        'direction': direction,
      },
    );
  }

  Completer<EpubLocation> currentLocationCompleter = Completer<EpubLocation>();

  ///Returns current location of epub viewer
  Future<EpubLocation> getCurrentLocation() async {
    checkEpubLoaded();
    _cancelIfPending(currentLocationCompleter, 'Cancelled by new request');
    _currentLocationRequestId++;
    currentLocationCompleter = Completer<EpubLocation>();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'getCurrentLocation(requestId)',
      arguments: {'requestId': _currentLocationRequestId},
    );
    return await currentLocationCompleter.future;
  }

  ///Returns list of [EpubChapter] from epub,
  /// should be called after onChaptersLoaded callback, otherwise returns empty list
  List<EpubChapter> getChapters() {
    checkEpubLoaded();
    return _chapters;
  }

  Future<List<EpubChapter>> parseChapters() async {
    if (_chapters.isNotEmpty) return _chapters;

    checkEpubLoaded();

    final result = await webViewController!.evaluateJavascript(
      source: 'getChapters()',
    );

    _chapters = parseChapterList(result);
    return _chapters;
  }

  Future<EpubMetadata> getMetadata() async {
    checkEpubLoaded();
    final result = await webViewController!.evaluateJavascript(
      source: 'getBookInfo()',
    );
    return EpubMetadata.fromJson(result);
  }

  Completer<List<EpubSearchResult>> searchResultCompleter =
      Completer<List<EpubSearchResult>>();

  ///Search in epub using query string
  ///Returns a list of [EpubSearchResult]
  ///
  ///Results are capped at 200 hits. Set [includeXPath] to populate
  ///[EpubSearchResult.xpath]; it reloads every hit's spine item, so it is off
  ///by default and only worth paying for if you need the XPointer.
  Future<List<EpubSearchResult>> search({
    ///Search query string
    required String query,
    bool includeXPath = false,
  }) async {
    if (query.isEmpty) return [];
    checkEpubLoaded();
    _cancelIfPending(searchResultCompleter, 'Cancelled by new request');
    _searchRequestId++;
    searchResultCompleter = Completer<List<EpubSearchResult>>();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'searchInBook(query, requestId, includeXPath)',
      arguments: {
        'query': query,
        'requestId': _searchRequestId,
        'includeXPath': includeXPath,
      },
    );
    return await searchResultCompleter.future;
  }

  ///Adds a highlight to epub viewer
  void addHighlight({
    ///Cfi string of the desired location
    required String cfi,

    ///Color of the highlight
    Color color = Colors.yellow,

    ///Opacity of the highlight
    double opacity = 0.3,
  }) {
    var colorHex = color.toHex();
    var opacityString = opacity.toString();
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(
      functionBody: 'addHighlight(cfi, colorHex, opacity)',
      arguments: {
        'cfi': cfi,
        'colorHex': colorHex,
        'opacity': opacityString,
      },
    );
  }

  ///Adds a underline annotation
  void addUnderline({required String cfi}) {
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(
      functionBody: 'addUnderLine(cfi)',
      arguments: {'cfi': cfi},
    );
  }

  ///Adds a mark annotation
  // addMark({required String cfi}) {
  //   checkEpubLoaded();
  //   webViewController?.evaluateJavascript(source: 'addMark("$cfi")');
  // }

  ///Removes a highlight from epub viewer
  void removeHighlight({required String cfi}) {
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(
      functionBody: 'removeHighlight(cfi)',
      arguments: {'cfi': cfi},
    );
  }

  ///Removes a underline from epub viewer
  void removeUnderline({required String cfi}) {
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(
      functionBody: 'removeUnderLine(cfi)',
      arguments: {'cfi': cfi},
    );
  }

  ///Removes a mark from epub viewer
  // removeMark({required String cfi}) {
  //   checkEpubLoaded();
  //   webViewController?.evaluateJavascript(source: 'removeMark("$cfi")');
  // }

  ///Clears any active text selection in the epub viewer
  void clearSelection() {
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(functionBody: 'clearSelection()');
  }

  ///Set [EpubSpread] value
  Future<void> setSpread({required EpubSpread spread}) async {
    checkEpubLoaded();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'setSpread(spread)',
      arguments: {'spread': spread.name},
    );
  }

  ///Set [EpubFlow] value
  Future<void> setFlow({required EpubFlow flow}) async {
    checkEpubLoaded();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'setFlow(flow)',
      arguments: {'flow': flow.name},
    );
  }

  /// Selects the page-change animation played on every turn.
  ///
  /// epub.js itself has no transition API, so this drives a custom layer in
  /// `epubView.js` that tweens the viewer around the page swap. Accepts
  /// `slide`, `curl`, `overlay`, `shift`, `scroll` or `none`. All of them run
  /// over a paginated rendition — `scroll` animates the page up from the
  /// bottom edge rather than switching epub.js to its scrolled flow, so pair
  /// it with [EpubViewer.verticalPageNavigation] to move the gesture onto the
  /// vertical axis too. Only `none` turns instantly.
  Future<void> setPageTransition({required String mode}) async {
    checkEpubLoaded();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'setPageTransition(mode)',
      arguments: {'mode': mode},
    );
  }

  ///Set [EpubManager] value
  Future<void> setManager({required EpubManager manager}) async {
    checkEpubLoaded();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'setManager(manager)',
      arguments: {'manager': manager.name},
    );
  }

  ///Adjust font size in epub viewer
  Future<void> setFontSize({required double fontSize}) async {
    checkEpubLoaded();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'setFontSize(fontSize)',
      arguments: {'fontSize': fontSize},
    );
  }

  ///Set font family in epub viewer.
  ///[fontBase64] is the base64-encoded font file (ttf/otf).
  ///[fontMimeType] defaults to 'font/truetype' for ttf, use 'font/opentype' for otf.
  Future<void> setFontFamily({
    required String fontFamily,
    String? fontBase64,
    String fontMimeType = 'font/truetype',
  }) async {
    checkEpubLoaded();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'setFontFamily(fontFamily, fontBase64, fontMimeType)',
      arguments: {
        'fontFamily': fontFamily,
        'fontBase64': fontBase64 ?? '',
        'fontMimeType': fontMimeType,
      },
    );
  }

  Future<void> updateTheme({required EpubTheme theme}) async {
    checkEpubLoaded();
    String? foregroundColor = theme.foregroundColor?.toHex();
    String? backgroundColor;
    final bgDecoration = theme.backgroundDecoration;
    if (bgDecoration is BoxDecoration && bgDecoration.color != null) {
      backgroundColor = bgDecoration.color!.toHex();
    }
    final customCss = theme.customCss;
    await webViewController?.callAsyncJavaScript(
      functionBody: 'updateTheme(backgroundColor, foregroundColor, customCss)',
      arguments: {
        'backgroundColor': backgroundColor,
        'foregroundColor': foregroundColor,
        'customCss': customCss,
      },
    );
  }

  Completer<EpubTextExtractRes>? _pageTextCompleter;
  Completer<Rect?> cfiRectCompleter = Completer<Rect?>();

  /// Safely complete the page text completer
  void completePageText(EpubTextExtractRes result) {
    if (_pageTextCompleter != null && !_pageTextCompleter!.isCompleted) {
      _pageTextCompleter!.complete(result);
    }
  }

  ///Extract text from a given cfi range,
  Future<EpubTextExtractRes> extractText({
    ///start cfi
    required String startCfi,

    ///end cfi
    required String endCfi,
  }) async {
    checkEpubLoaded();
    // Complete previous completer if it exists and isn't completed
    if (_pageTextCompleter != null && !_pageTextCompleter!.isCompleted) {
      try {
        _pageTextCompleter!.completeError('Cancelled by new request');
      } catch (e) {
        // Ignore if already completed
      }
    }
    _pageTextCompleter = Completer<EpubTextExtractRes>();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'getTextFromCfi(startCfi, endCfi)',
      arguments: {'startCfi': startCfi, 'endCfi': endCfi},
    );
    return _pageTextCompleter!.future;
  }

  ///Get bounding rectangle for a given CFI range
  ///Returns WebView-relative coordinates in pixels, or null if rect cannot be determined
  Future<Rect?> getRectFromCfi(String cfiRange) async {
    checkEpubLoaded();
    cfiRectCompleter = Completer<Rect?>();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'getRectFromCfi(cfiRange)',
      arguments: {'cfiRange': cfiRange},
    );
    return cfiRectCompleter.future;
  }

  ///Extracts text content from current page
  Future<EpubTextExtractRes> extractCurrentPageText() async {
    checkEpubLoaded();
    // Complete previous completer if it exists and isn't completed
    if (_pageTextCompleter != null && !_pageTextCompleter!.isCompleted) {
      try {
        _pageTextCompleter!.completeError('Cancelled by new request');
      } catch (e) {
        // Ignore if already completed
      }
    }
    _pageTextCompleter = Completer<EpubTextExtractRes>();
    await webViewController?.callAsyncJavaScript(
      functionBody: 'getCurrentPageText()',
    );
    return _pageTextCompleter!.future;
  }

  ///Given a percentage moves to the corresponding page
  ///Progress percentage should be between 0.0 and 1.0
  void toProgressPercentage(double progressPercent) {
    assert(
      progressPercent >= 0.0 && progressPercent <= 1.0,
      'Progress percentage must be between 0.0 and 1.0',
    );
    checkEpubLoaded();
    webViewController?.callAsyncJavaScript(
      functionBody: 'toProgress(progressPercent)',
      arguments: {'progressPercent': progressPercent},
    );
  }

  ///Moves to the first page of the epub
  void moveToFistPage() {
    toProgressPercentage(0.0);
  }

  ///Moves to the last page of the epub
  void moveToLastPage() {
    toProgressPercentage(1.0);
  }

  ///Moves to the first page of the epub
  void moveToFirstPage() {
    toProgressPercentage(0.0);
  }

  void checkEpubLoaded() {
    if (webViewController == null) {
      throw Exception(
        "Epub viewer is not loaded, wait for onEpubLoaded callback",
      );
    }
    if (!_bookLoaded) {
      // The WebView exists, but epub.js hasn't finished loadBook() yet, so
      // the `rendition` object every command below acts on doesn't exist —
      // this call reaches the JS side and does nothing. Kept as a log rather
      // than a thrown error (unlike the webViewController check above) so
      // existing callers that fire during this narrow loading window keep
      // their current behaviour; this just makes that behaviour visible
      // instead of a silent no-op.
      developer.log(
        '⚠️ EpubController command issued before the book finished loading — likely a no-op',
        name: 'sakura_epub',
      );
    }
  }
}
