import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:sakura_epub/sakura_epub.dart';

import 'utils.dart';
import 'utils/pinch_scale_tracker.dart';

/// Bytes sent to the WebView per bridge call. A multiple of three, so every
/// chunk is a complete base64 string on its own.
const _bookChunkBytes = 3 * 256 * 1024;

/// Callback for text selection events with WebView-relative coordinates.
///
/// Provides precise positioning information for implementing custom selection UI.
/// All rectangles are relative to the WebView's coordinate system (not screen coordinates).
///
/// Parameters:
/// * [selectedText] - The text that was selected
/// * [cfiRange] - The EPUB CFI (Canonical Fragment Identifier) range for the selection
/// * [selectionRect] - The bounding rectangle of the selected text (WebView-relative)
/// * [viewRect] - The bounding rectangle of the entire WebView
typedef EpubSelectionCallback = void Function(
  String selectedText,
  String cfiRange,
  Rect selectionRect,
  Rect viewRect,
);

class EpubViewer extends StatefulWidget {
  const EpubViewer({
    super.key,
    required this.epubController,
    required this.epubSource,
    this.initialCfi,
    this.initialXPath,
    this.initialLocations,
    this.initialFontFamily,
    this.initialFontBase64,
    this.initialFontMimeType = 'font/truetype',
    this.onChaptersLoaded,
    this.onEpubLoaded,
    this.onLocationLoaded,
    this.onLocationsGenerated,
    this.onRelocated,
    this.onTextSelected,
    this.displaySettings,
    this.selectionContextMenu,
    this.onAnnotationClicked,
    this.onSelection,
    this.onSelectionChanging,
    this.onDeselection,
    this.onInitialPositionLoading,
    this.onInitialPositionLoaded,
    this.onEpubLoadFailed,
    this.onOpeningProgress,
    this.onRendererGone,
    this.onTouchDown,
    this.onTouchUp,
    this.onPinchScaleEnd,
    this.onPermissionRequest,
    this.suppressNativeContextMenu = false,
    this.clearSelectionOnPageChange = true,
    this.selectAnnotationRange = false,
    this.verticalPageNavigation = false,
  });

  //Epub controller to manage epub
  final EpubController epubController;

  ///Epub source, accepts url, file or assets
  ///opf format is not tested, use with caution
  final EpubSource epubSource;

  /// Optional two-finger scale callback, reported once on release. Native
  /// WebView page magnification works independently when this is null.
  final ValueChanged<double>? onPinchScaleEnd;

  ///Initial cfi string to  specify which part of epub to load initially
  ///if null, the first chapter will be loaded
  final String? initialCfi;

  ///Initial xpath/XPointer string to specify which part of epub to load initially
  ///if null and initialCfi is also null, the first chapter will be loaded
  final String? initialXPath;

  ///A previously-saved `book.locations.save()` JSON string (see
  ///[onLocationsGenerated]). When provided, the book skips the multi-second
  ///`book.locations.generate()` scan and loads this instead — the page count
  ///and progress bar are then available immediately rather than a few
  ///seconds into every single open of the same book.
  final String? initialLocations;

  ///Reader body font, applied *before* the book is laid out for the first
  ///time rather than pushed in afterwards with [EpubController.setFontFamily].
  ///
  ///The distinction matters for [initialCfi]: a typeface has its own metrics,
  ///so swapping one in after the book has rendered repaginates it (see
  ///`setFontFamily` in epubView.js, which resets the page metrics for exactly
  ///that reason). Pagination is what decides which screen a given CFI falls
  ///on, so a book opened at [initialCfi] and *then* given its font came to
  ///rest a screen either side of where it was left. Handing the font over
  ///here means the very first layout is already the final one.
  ///
  ///[initialFontBase64] is the font file itself — the WebView can't reach the
  ///host app's registered families, so it travels as a base64 `@font-face`.
  final String? initialFontFamily;
  final String? initialFontBase64;
  final String initialFontMimeType;

  ///Call back when epub is loaded and displayed
  final VoidCallback? onEpubLoaded;

  /// Callback when the location are generated for epub, progress will be only available after this
  final VoidCallback? onLocationLoaded;

  ///Callback with the freshly generated `book.locations.save()` JSON, fired
  ///once after a fresh `book.locations.generate()` scan (never fires when
  ///[initialLocations] was used, since nothing new was generated). Persist
  ///this and hand it back in as [initialLocations] on the next open.
  final ValueChanged<String>? onLocationsGenerated;

  ///Call back when chapters are loaded
  final ValueChanged<List<EpubChapter>>? onChaptersLoaded;

  ///Call back when epub page changes
  final ValueChanged<EpubLocation>? onRelocated;

  ///Callback when initial position loading starts (for showing progress indicator)
  ///Receives the type: 'xpath' or 'cfi'
  final ValueChanged<String>? onInitialPositionLoading;

  ///Callback when initial position loading completes
  final VoidCallback? onInitialPositionLoaded;

  ///Callback when the book fails to open or fails to render a page — either
  ///the file itself is corrupt/unsupported (book.open rejects) or epub.js
  ///can't display the requested location (rendition's `displayError` event).
  ///Without this, a bad file leaves the caller waiting on [onEpubLoaded]
  ///forever with no signal that it never will fire.
  final VoidCallback? onEpubLoadFailed;

  /// Fired whenever opening moves forward, so a caller's watchdog can tell a
  /// slow phone still working through a large book from one that is stuck.
  final VoidCallback? onOpeningProgress;

  /// Fired instead of [onEpubLoadFailed] when the OS takes the WebView's
  /// renderer away. This viewer is dead afterwards; mount a new one to resume.
  final VoidCallback? onRendererGone;

  ///Call back when text selection changes
  final ValueChanged<EpubTextSelection>? onTextSelected;

  ///initial display settings
  final EpubDisplaySettings? displaySettings;

  ///Callback for handling annotation click (Highlight and Underline)
  ///Provides the CFI range and the selection rect (same format as onSelection)
  final void Function(String cfiRange, Map<String, dynamic>? rect)?
      onAnnotationClicked;

  /// Context menu for text selection.
  /// If null, the default context menu will be used.
  final ContextMenu? selectionContextMenu;

  /// Whether to suppress the native context menu entirely.
  /// When true, no native context menu will be shown on text selection.
  /// Use with [onSelection] to implement custom selection UI.
  final bool suppressNativeContextMenu;

  /// Callback when text is selected with WebView-relative coordinates.
  ///
  /// Fires when:
  /// * User completes initial text selection
  /// * User finishes dragging selection handles (after a 300ms debounce)
  ///
  /// Use this callback to display custom UI at the selection position.
  /// Coordinates are relative to the WebView, not the screen.
  ///
  /// See also:
  /// * [onSelectionChanging] - Called while user is actively dragging handles
  /// * [onDeselection] - Called when selection is cleared
  final EpubSelectionCallback? onSelection;

  /// Callback fired continuously while the user is dragging selection handles.
  ///
  /// This callback helps prevent UI flicker and performance issues by allowing you to
  /// hide custom selection UI while the user is actively adjusting the selection.
  /// Once dragging stops, [onSelection] will be called with the final selection.
  ///
  /// Typical usage:
  /// ```dart
  /// onSelectionChanging: () {
  ///   // Hide custom selection UI while user drags handles
  ///   setState(() => showSelectionMenu = false);
  /// }
  /// ```
  ///
  /// See also:
  /// * [onSelection] - Called when selection is finalized
  final VoidCallback? onSelectionChanging;

  /// Callback when text selection is cleared.
  ///
  /// Fired when the user taps elsewhere or explicitly clears the selection.
  /// Use this to hide any custom selection UI.
  final VoidCallback? onDeselection;

  /// Whether to automatically clear text selection when navigating to a new page.
  ///
  /// When true (default), text selection will be cleared when the user navigates
  /// to a different page using next(), previous(), or toCfi(). This is the standard
  /// behavior in most e-reader applications.
  ///
  /// Set to false if you want to preserve selection across page changes, though
  /// note that the selection may not be visible on the new page.
  final bool clearSelectionOnPageChange;

  /// Whether to programmatically select annotation ranges when clicked.
  ///
  /// When true, clicking on an annotation (highlight/underline) will automatically
  /// select the text range, triggering the selection event with the correct rect.
  /// This is useful for displaying custom selection UI for annotations.
  ///
  /// When false (default), annotation clicks will only trigger [onAnnotationClicked]
  /// without programmatically selecting the text.
  final bool selectAnnotationRange;

  /// Turns pages on *vertical* flicks (swipe up = next) instead of horizontal
  /// ones, for reading modes that move down the book rather than across it.
  ///
  /// This is about the gesture axis alone, not [EpubFlow]: a vertical page
  /// animation can be played over a perfectly ordinary `paginated` rendition,
  /// and when it is, a horizontal swipe driving it reads as the page flying in
  /// from the wrong direction. Android decides the same thing inside
  /// `epubView.js`'s detectSwipe callback; this flag is what the iOS detector
  /// below — which exists because WKWebView never delivers the touch sequence
  /// that JS path relies on — reads instead.
  final bool verticalPageNavigation;

  /// Callback fired when the user touches down on the EPUB viewer.
  ///
  /// Provides normalized coordinates (0.0-1.0) relative to the WebView dimensions.
  /// Coordinates use the same calculation logic as selection coordinates.
  ///
  /// Fires regardless of whether there's an active text selection, allowing you to:
  /// * Determine which zone of the EPUB viewer was tapped
  /// * Compare tap location with selection location to trigger selection-specific pop-ups
  /// * Control navigation and menus based on tap position
  ///
  /// Parameters:
  /// * [x] - Normalized X coordinate (0.0 = left edge, 1.0 = right edge)
  /// * [y] - Normalized Y coordinate (0.0 = top edge, 1.0 = bottom edge)
  final void Function(double x, double y)? onTouchDown;

  /// Callback fired when the user releases a touch on the EPUB viewer.
  ///
  /// Provides normalized coordinates (0.0-1.0) relative to the WebView dimensions.
  /// Coordinates use the same calculation logic as selection coordinates.
  ///
  /// Fires regardless of whether there's an active text selection, allowing you to:
  /// * Determine which zone of the EPUB viewer was tapped
  /// * Compare tap location with selection location to trigger selection-specific pop-ups
  /// * Control navigation and menus based on tap position
  ///
  /// Parameters:
  /// * [x] - Normalized X coordinate (0.0 = left edge, 1.0 = right edge)
  /// * [y] - Normalized Y coordinate (0.0 = top edge, 1.0 = bottom edge)
  final void Function(double x, double y)? onTouchUp;

  /// Custom permission handler for webview permission requests.
  /// If null, permissions are denied by default.
  final Future<PermissionResponse> Function(PermissionRequest request)?
      onPermissionRequest;

  @override
  State<EpubViewer> createState() => _EpubViewerState();
}

class _EpubViewerState extends State<EpubViewer> {
  final GlobalKey webViewKey = GlobalKey();

  Timer?
      _selectionCheckTimer; // Timer to periodically verify selection still exists
  Timer? _longPressDelayTimer;
  Timer? _longPressSelectionTimer;

  InAppWebViewController? webViewController;
  bool _bookLoadStarted = false;
  bool _openingFailed = false;

  InAppWebViewSettings settings = InAppWebViewSettings(
    isInspectable: kDebugMode,
    javaScriptEnabled: true,
    useOnRenderProcessGone: true,
    mediaPlaybackRequiresUserGesture: false,
    transparentBackground: true,
    // Let the WebView magnify the current page around the fingers. Changing
    // the EPUB font size on pinch repaginates and moves the reading position.
    supportZoom: true,
    builtInZoomControls: true,
    displayZoomControls: false,
    allowsInlineMediaPlayback: true,
    disableLongPressContextMenuOnLinks: false,
    iframeAllowFullscreen: true,
    allowsLinkPreview: false,
    verticalScrollBarEnabled: false,
    selectionGranularity: SelectionGranularity.CHARACTER,
    // iOS: stop WKWebView's own rubber-band scroll from swallowing the
    // horizontal drag we use for page turns (see the iOS Listener in build()).
    disallowOverScroll: Platform.isIOS,
  );

  // Tracks gestures for iOS and for Android's vertical page mode.
  Offset? _swipeStartPos;
  int _swipeStartTime = 0;
  bool _hasActiveSelection = false;
  final PinchScaleTracker _pinch = PinchScaleTracker();

  @override
  void initState() {
    super.initState();
  }

  /// Block or unblock gestures using CSS touch-action when selection is active
  void _blockGesturesWhenSelected(bool block) {
    if (!mounted || webViewController == null) return;

    // Use CSS touch-action to block horizontal panning/swiping when selection exists
    // This works at the browser level, before JavaScript event handlers
    // We apply it to the parent document and iframe elements (not sandboxed contents)
    webViewController?.evaluateJavascript(
      source: 'blockGesturesWhenSelected(${block ? 'true' : 'false'})',
    );
  }

  void _handleSelection({
    required Map<String, dynamic>? rect,
    required String selectedText,
    required String cfi,
  }) {
    if (!mounted) return;

    try {
      final renderBox = context.findRenderObject() as RenderBox;
      final webViewSize = renderBox.size;

      if (rect == null) {
        // Still call onTextSelected for basic selection functionality
        widget.onTextSelected?.call(
          EpubTextSelection(selectedText: selectedText, selectionCfi: cfi),
        );
        return;
      }

      // Convert relative coordinates (0-1) to actual WebView coordinates
      final left = (rect['left'] as num).toDouble();
      final top = (rect['top'] as num).toDouble();
      final width = (rect['width'] as num).toDouble();
      final height = (rect['height'] as num).toDouble();

      final scaledRect = Rect.fromLTWH(
        left * webViewSize.width,
        top * webViewSize.height,
        width * webViewSize.width,
        height * webViewSize.height,
      );

      // Create viewRect in WebView-relative coordinates
      final viewRect = Rect.fromLTWH(
        0,
        0,
        webViewSize.width,
        webViewSize.height,
      );

      // Provide WebView-relative coordinates (not screen coordinates)
      widget.onSelection?.call(
        selectedText,
        cfi,
        scaledRect, // WebView-relative coordinates
        viewRect,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error in _handleSelection: $e");
      }
    }
  }

  void addJavaScriptHandlers() {
    webViewController?.addJavaScriptHandler(
      handlerName: 'openingStage',
      callback: (data) {
        if (!mounted || _openingFailed || widget.epubController.isBookLoaded) {
          return;
        }
        if (data.isNotEmpty &&
            const ['opening_archive', 'archive_opened'].contains(data[0])) {
          widget.epubController.recordOpeningDiagnostic('stage', data[0]);
          widget.onOpeningProgress?.call();
        }
      },
    );
    webViewController?.addJavaScriptHandler(
      handlerName: "displayed",
      callback: (data) {
        if (!mounted || _openingFailed) return;
        widget.epubController.recordOpeningDiagnostic('stage', 'displayed');
        widget.epubController.markBookLoaded();
        widget.onEpubLoaded?.call();
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "displayError",
      callback: (data) {
        _failOpening('display_error');
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "chapters",
      callback: (data) async {
        final chapters = await widget.epubController.parseChapters();
        widget.onChaptersLoaded?.call(chapters);
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "selection",
      callback: (data) {
        final cfiString = data[0] as String;
        final selectedText = data[1] as String;
        Map<String, dynamic>? rect;
        String? selectionXpath;

        try {
          if (data.length > 2 && data[2] != null) {
            rect = Map<String, dynamic>.from(data[2] as Map);
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error parsing selection rect: $e');
          }
          rect = null;
        }

        try {
          if (data.length > 3 && data[3] != null) {
            selectionXpath = data[3] as String?;
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error parsing selection xpath: $e');
          }
          selectionXpath = null;
        }

        // Block gestures when selection is active
        _hasActiveSelection = true;
        _blockGesturesWhenSelected(true);
        _startSelectionMonitoring();

        // Always call basic text selection callback
        widget.onTextSelected?.call(
          EpubTextSelection(
            selectedText: selectedText,
            selectionCfi: cfiString,
            selectionXpath: selectionXpath,
          ),
        );

        // If we have coordinates and a selection callback, provide full selection info
        if (rect != null && widget.onSelection != null) {
          _handleSelection(
            rect: rect,
            selectedText: selectedText,
            cfi: cfiString,
          );
        }
      },
    );

    // Add deselection handler
    webViewController?.addJavaScriptHandler(
      handlerName: 'selectionCleared',
      callback: (args) {
        _hasActiveSelection = false;
        _stopSelectionMonitoring();
        _blockGesturesWhenSelected(false);
        widget.onDeselection?.call();
      },
    );

    // Add selection changing handler (dragging handles)
    webViewController?.addJavaScriptHandler(
      handlerName: 'selectionChanging',
      callback: (args) {
        widget.onSelectionChanging?.call();
      },
    );

    // Add touch down handler
    webViewController?.addJavaScriptHandler(
      handlerName: 'onTouchDown',
      callback: (data) {
        try {
          if (data.length >= 2) {
            final x = (data[0] as num).toDouble();
            final y = (data[1] as num).toDouble();
            widget.onTouchDown?.call(x, y);
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error parsing onTouchDown coordinates: $e');
          }
        }
      },
    );

    // Add touch up handler
    webViewController?.addJavaScriptHandler(
      handlerName: 'onTouchUp',
      callback: (data) {
        try {
          if (data.length >= 2) {
            final x = (data[0] as num).toDouble();
            final y = (data[1] as num).toDouble();
            widget.onTouchUp?.call(x, y);
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error parsing onTouchUp coordinates: $e');
          }
        }
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "search",
      callback: (data) async {
        if (data.isEmpty) return;
        final payload = data[0];
        int? requestId;
        dynamic resultsPayload;

        if (payload is Map && payload.containsKey('results')) {
          final rawId = payload['requestId'];
          if (rawId is num) {
            requestId = rawId.toInt();
          } else if (rawId is String) {
            requestId = int.tryParse(rawId);
          }
          resultsPayload = payload['results'];
        } else {
          resultsPayload = payload;
        }

        if (requestId != null &&
            requestId != widget.epubController.activeSearchRequestId) {
          return;
        }

        if (resultsPayload is! List) {
          if (!widget.epubController.searchResultCompleter.isCompleted) {
            widget.epubController.searchResultCompleter.completeError(
              Exception('Invalid search results'),
            );
          }
          return;
        }

        if (!widget.epubController.searchResultCompleter.isCompleted) {
          widget.epubController.searchResultCompleter.complete(
            List<EpubSearchResult>.from(
              resultsPayload.map((e) => EpubSearchResult.fromJson(e)),
            ),
          );
        }
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "relocated",
      callback: (data) {
        var location = data[0];
        widget.onRelocated?.call(EpubLocation.fromJson(location));
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: 'locationLoaded',
      callback: (arguments) {
        widget.onLocationLoaded?.call();
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: 'locationsGenerated',
      callback: (data) {
        if (data.isEmpty || data[0] is! String) return;
        widget.onLocationsGenerated?.call(data[0] as String);
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: 'initialPositionLoading',
      callback: (data) {
        String type = 'cfi';
        if (data.isNotEmpty) {
          try {
            if (data[0] is Map) {
              type = (data[0] as Map)['type'] ?? 'cfi';
            } else if (data[0] is String) {
              type = data[0] as String;
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint('Error parsing initialPositionLoading type: $e');
            }
          }
        }
        widget.onInitialPositionLoading?.call(type);
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: 'initialPositionLoaded',
      callback: (arguments) {
        widget.onInitialPositionLoaded?.call();
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "readyToLoad",
      callback: (data) => _startBookLoad(),
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "markClicked",
      callback: (data) {
        String cfi = data[0];
        Map<String, dynamic>? rect;
        try {
          if (data.length > 1 && data[1] != null) {
            rect = Map<String, dynamic>.from(data[1] as Map);
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error parsing annotation rect: $e');
          }
          rect = null;
        }
        widget.onAnnotationClicked?.call(cfi, rect);
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "epubText",
      callback: (data) {
        var text = data[0].trim();
        var cfi = data[1];
        String? xpathRange;
        try {
          if (data.length > 2 && data[2] != null) {
            xpathRange = data[2] as String?;
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error parsing xpathRange: $e');
          }
          xpathRange = null;
        }
        widget.epubController.completePageText(
          EpubTextExtractRes(text: text, cfiRange: cfi, xpathRange: xpathRange),
        );
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "cfiRect",
      callback: (data) {
        try {
          if (data.isNotEmpty && data[0] != null) {
            final rectData = data[0] as Map<String, dynamic>;
            final rect = Rect.fromLTRB(
              (rectData['left'] as num).toDouble(),
              (rectData['top'] as num).toDouble(),
              (rectData['right'] as num).toDouble(),
              (rectData['bottom'] as num).toDouble(),
            );
            if (!widget.epubController.cfiRectCompleter.isCompleted) {
              widget.epubController.cfiRectCompleter.complete(rect);
            }
          } else {
            if (!widget.epubController.cfiRectCompleter.isCompleted) {
              widget.epubController.cfiRectCompleter.complete(null);
            }
          }
        } catch (e) {
          if (!widget.epubController.cfiRectCompleter.isCompleted) {
            widget.epubController.cfiRectCompleter.completeError(e);
          }
        }
      },
    );

    webViewController?.addJavaScriptHandler(
      handlerName: "currentLocation",
      callback: (data) {
        if (data.isEmpty || data[0] == null) {
          if (!widget.epubController.currentLocationCompleter.isCompleted) {
            widget.epubController.currentLocationCompleter.completeError(
              Exception('Invalid location data'),
            );
          }
          return;
        }

        final payload = data[0];
        int? requestId;
        Map<String, dynamic>? locationData;

        if (payload is Map && payload.containsKey('location')) {
          final rawId = payload['requestId'];
          if (rawId is num) {
            requestId = rawId.toInt();
          } else if (rawId is String) {
            requestId = int.tryParse(rawId);
          }
          final rawLocation = payload['location'];
          if (rawLocation is Map) {
            locationData = Map<String, dynamic>.from(rawLocation);
          }
        } else if (payload is Map) {
          locationData = Map<String, dynamic>.from(payload);
        }

        if (requestId != null &&
            requestId != widget.epubController.activeLocationRequestId) {
          return;
        }

        if (locationData == null) {
          if (!widget.epubController.currentLocationCompleter.isCompleted) {
            widget.epubController.currentLocationCompleter.completeError(
              Exception('Invalid location data'),
            );
          }
          return;
        }

        try {
          final location = EpubLocation(
            startCfi: locationData['startCfi'],
            endCfi: locationData['endCfi'],
            startXpath: locationData['startXpath'],
            endXpath: locationData['endXpath'],
            progress: (locationData['progress'] as num).toDouble(),
          );
          if (!widget.epubController.currentLocationCompleter.isCompleted) {
            widget.epubController.currentLocationCompleter.complete(location);
          }
        } catch (e) {
          if (!widget.epubController.currentLocationCompleter.isCompleted) {
            widget.epubController.currentLocationCompleter.completeError(e);
          }
        }
      },
    );
  }

  void _rendererGone(String code) =>
      _failOpening(code, notify: widget.onRendererGone);

  void _failOpening(String code, {VoidCallback? notify}) {
    if (!mounted || _openingFailed) return;
    _openingFailed = true;
    widget.epubController.recordOpeningDiagnostic('error', code);
    debugPrint(
        'EPUB opening failed: ${widget.epubController.openingDiagnostics}');
    (notify ?? widget.onEpubLoadFailed)?.call();
  }

  Future<void> _recordWebViewVersion() async {
    if (!Platform.isAndroid) return;
    try {
      final info = await InAppWebViewController.getCurrentWebViewPackage();
      if (!mounted || info == null) return;
      widget.epubController.recordOpeningDiagnostic(
          'WebView', '${info.packageName} ${info.versionName}');
    } catch (_) {
      // Opening the book must not depend on diagnostic package lookup.
    }
  }

  Future<void> _startBookLoad() async {
    // Both the JS bridge and onLoadStop may arrive, in either order. Loading
    // twice would replace the rendition and strand its first display promise.
    if (!mounted || _bookLoadStarted || _openingFailed) return;
    _bookLoadStarted = true;
    try {
      await loadBook();
    } catch (error) {
      if (kDebugMode) debugPrint('EPUB load failed: $error');
      _failOpening('load_exception');
    }
  }

  Future<void> _callOrThrow(
      String functionBody, Map<String, dynamic> arguments) async {
    final result = await webViewController?.callAsyncJavaScript(
        functionBody: functionBody, arguments: arguments);
    if (result == null || result.error != null) {
      throw StateError(result?.error ?? 'WebView is gone');
    }
  }

  /// Streams the book into the page piece by piece, so neither side ever
  /// holds a base64 copy of the whole file.
  Future<void> _sendBookData() async {
    Future<void> send(List<int> bytes) async {
      await _callOrThrow(
          'appendBookData(chunk);', {'chunk': base64Encode(bytes)});
      if (mounted) widget.onOpeningProgress?.call();
    }

    final path = widget.epubSource.filePath;
    if (path == null) {
      final bytes = await widget.epubSource.epubData;
      await _callOrThrow('beginBookData(total);', {'total': bytes.length});
      for (var at = 0; mounted && at < bytes.length; at += _bookChunkBytes) {
        final end = at + _bookChunkBytes;
        await send(Uint8List.sublistView(
            bytes, at, end < bytes.length ? end : bytes.length));
      }
      return;
    }
    final file = await File(path).open();
    try {
      await _callOrThrow(
          'beginBookData(total);', {'total': await file.length()});
      while (mounted) {
        final bytes = await file.read(_bookChunkBytes);
        if (bytes.isEmpty) break;
        await send(bytes);
      }
    } finally {
      await file.close();
    }
  }

  Future<void> loadBook() async {
    final displaySettings = widget.displaySettings ?? EpubDisplaySettings();
    String manager = displaySettings.manager.name;
    String flow = displaySettings.flow.name;
    String spread = displaySettings.spread.name;
    bool snap = displaySettings.snap;
    bool allowScripted = displaySettings.allowScriptedContent;
    String cfi = widget.initialCfi ?? "";
    String? initialXPath = widget.initialXPath;
    String direction = widget.displaySettings?.defaultDirection.name ??
        EpubDefaultDirection.ltr.name;
    int fontSize = displaySettings.fontSize;

    // Turn OFF epub.js's own Snap manager (native scroll + CSS scroll-snap) on
    // both platforms so page turns are driven the same way everywhere:
    //  - Android: epubView.js `detectSwipe` computes the gesture from the
    //    content iframe's touch events, which Android's WebView delivers
    //    reliably.
    //  - iOS: WKWebView doesn't reliably deliver a moving touch sequence to the
    //    iframe, so JS never sees the swipe. We detect it at the Flutter
    //    Listener level in build() instead and call next()/prev() directly.
    // Either way, leaving snap on would fight our page turns (double-advance),
    // so useCustomSwipe suppresses it (loadBook uses `snap && !useCustomSwipe`).
    bool useCustomSwipe = Platform.isIOS ||
        (Platform.isAndroid && !displaySettings.useSnapAnimationAndroid);

    String? foregroundColor =
        widget.displaySettings?.theme?.foregroundColor?.toHex();

    // Extract background color from the theme's BoxDecoration if available
    String? backgroundColor;
    final bgDecoration = widget.displaySettings?.theme?.backgroundDecoration;
    if (bgDecoration is BoxDecoration && bgDecoration.color != null) {
      backgroundColor = bgDecoration.color!.toHex();
    }

    final customCss = widget.displaySettings?.theme?.customCss;

    bool clearSelectionOnPageChange = widget.clearSelectionOnPageChange;

    widget.epubController.recordOpeningDiagnostic('stage', 'reading_file');
    await _sendBookData();
    if (!mounted) return;

    widget.epubController.recordOpeningDiagnostic('stage', 'starting_epub_js');
    final result = await webViewController?.callAsyncJavaScript(
      functionBody:
          'loadBook(cfi, initialXPath, manager, flow, spread, snap, allowScriptedContent, direction, useCustomSwipe, backgroundColor, foregroundColor, fontSize, clearSelectionOnNav, selectAnnotationRangeParam, customCss, savedLocations, fontFamily, fontBase64, fontMimeType); return true;',
      arguments: {
        'cfi': cfi,
        'initialXPath': initialXPath,
        'manager': manager,
        'flow': flow,
        'spread': spread,
        'snap': snap,
        'allowScriptedContent': allowScripted,
        'direction': direction,
        'useCustomSwipe': useCustomSwipe,
        'backgroundColor': backgroundColor,
        'foregroundColor': foregroundColor,
        'fontSize': fontSize,
        'clearSelectionOnNav': clearSelectionOnPageChange,
        'selectAnnotationRangeParam': widget.selectAnnotationRange,
        'customCss': customCss,
        'savedLocations': widget.initialLocations,
        'fontFamily': widget.initialFontFamily,
        'fontBase64': widget.initialFontBase64,
        'fontMimeType': widget.initialFontMimeType,
      },
    );
    if (!mounted || _openingFailed) return;
    if (result == null || result.error != null || result.value != true) {
      _failOpening('javascript_start_failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget webView = InAppWebView(
      contextMenu: widget.suppressNativeContextMenu
          ? ContextMenu(
              menuItems: [],
              settings: ContextMenuSettings(
                hideDefaultSystemContextMenuItems: true,
              ),
            )
          : widget.selectionContextMenu,
      key: webViewKey,
      initialFile: 'packages/sakura_epub/lib/assets/webpage/html/swipe.html',
      initialSettings: settings
        ..disableVerticalScroll =
            Platform.isIOS ? true : (widget.displaySettings?.snap ?? false),
      onWebViewCreated: (controller) async {
        webViewController = controller;
        widget.epubController.setWebViewController(controller);
        widget.epubController
            .recordOpeningDiagnostic('stage', 'loading_reader_html');
        unawaited(_recordWebViewVersion());
        addJavaScriptHandlers();
      },
      onLoadStart: (controller, url) {},
      onPermissionRequest: (controller, request) async {
        if (widget.onPermissionRequest != null) {
          return await widget.onPermissionRequest!(request);
        }
        return PermissionResponse(
          resources: request.resources,
          action: PermissionResponseAction.DENY,
        );
      },
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        return NavigationActionPolicy.ALLOW;
      },
      onLoadStop: (controller, url) => _startBookLoad(),
      onReceivedError: (controller, request, error) {
        if (request.isForMainFrame == true) {
          _failOpening('reader_html_${error.type}');
        }
      },
      onRenderProcessGone: (controller, detail) {
        _rendererGone(detail.didCrash ? 'renderer_crash' : 'renderer_killed');
      },
      onWebContentProcessDidTerminate: (controller) {
        _rendererGone('web_content_terminated');
      },
      onProgressChanged: (controller, progress) {},
      onUpdateVisitedHistory: (controller, url, androidIsReload) {},
      onConsoleMessage: (controller, consoleMessage) {
        if (kDebugMode) {
          debugPrint("JS_LOG: ${consoleMessage.message}");
        }
      },
      onLongPressHitTestResult: (controller, hitTestResult) {
        // On iPad, long press creates selection but events don't fire
        // Trigger JavaScript to check for selection after a delay
        // Also set up periodic checking for selection changes (when handles are dragged)
        _longPressDelayTimer?.cancel();
        _longPressSelectionTimer?.cancel();
        _longPressDelayTimer = Timer(const Duration(milliseconds: 300), () {
          if (!mounted) return;
          controller.evaluateJavascript(
            source: 'checkSelectionAfterLongPress()',
          );

          // Set up periodic checking for selection changes (when handles are dragged)
          // Check every 150ms for up to 10 seconds after long press
          var checkCount = 0;
          var maxChecks = 67; // 67 * 150ms = ~10 seconds
          _longPressSelectionTimer =
              Timer.periodic(const Duration(milliseconds: 150), (timer) {
            if (!mounted) {
              timer.cancel();
              return;
            }
            checkCount++;
            if (checkCount > maxChecks) {
              timer.cancel();
              return;
            }

            controller.evaluateJavascript(
              source: 'checkSelectionPeriodically()',
            );
          });
        });
      },
      gestureRecognizers: {
        Factory<VerticalDragGestureRecognizer>(
          () => VerticalDragGestureRecognizer(),
        ),
        Factory<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(
            duration: const Duration(milliseconds: 30),
          ),
        ),
      },
    );

    // A Flutter pointer listener owns vertical page turns on both platforms:
    // WebViews can cancel the iframe touch stream during a vertical drag.
    // iOS also needs it for horizontal turns and touch callbacks. Android
    // keeps its JS touch callbacks so they are not delivered twice here.
    // Keep the raw pointer listener on every platform and page mode: Android
    // horizontal mode still needs two-finger zoom even though page swipes are
    // handled inside the iframe.
    webView = Listener(
      onPointerDown: (event) {
        _pinch.down(event.pointer, event.position);
        if (_pinch.suppressTapAndSwipe) {
          _swipeStartPos = null;
          return;
        }
        if (Platform.isIOS ||
            (Platform.isAndroid && widget.verticalPageNavigation)) {
          _swipeStartPos = event.position;
          _swipeStartTime = DateTime.now().millisecondsSinceEpoch;
        }

        if (Platform.isIOS) {
          final renderBox = context.findRenderObject() as RenderBox?;
          if (renderBox != null) {
            final localPos = renderBox.globalToLocal(event.position);
            final x = (localPos.dx / renderBox.size.width).clamp(0.0, 1.0);
            final y = (localPos.dy / renderBox.size.height).clamp(0.0, 1.0);
            widget.onTouchDown?.call(x, y);
          }
        }
      },
      onPointerMove: (event) => _pinch.move(event.pointer, event.position),
      onPointerUp: (event) {
        final wasPinch = _pinch.suppressTapAndSwipe;
        final scale = _pinch.up(event.pointer, event.position);
        if (scale != null) widget.onPinchScaleEnd?.call(scale);
        if (wasPinch) {
          _swipeStartPos = null;
          return;
        }
        if (Platform.isIOS) {
          final renderBox = context.findRenderObject() as RenderBox?;
          if (renderBox != null) {
            final localPos = renderBox.globalToLocal(event.position);
            final x = (localPos.dx / renderBox.size.width).clamp(0.0, 1.0);
            final y = (localPos.dy / renderBox.size.height).clamp(0.0, 1.0);
            widget.onTouchUp?.call(x, y);
          }
        }

        if ((Platform.isIOS ||
                (Platform.isAndroid && widget.verticalPageNavigation)) &&
            _swipeStartPos != null &&
            !_hasActiveSelection) {
          final duration =
              DateTime.now().millisecondsSinceEpoch - _swipeStartTime;
          final dx = event.position.dx - _swipeStartPos!.dx;
          final dy = event.position.dy - _swipeStartPos!.dy;
          // Every mode is paginated. In scroll mode this listener maps a
          // vertical flick to one page turn on both platforms. iOS uses it
          // for horizontal modes too, since WKWebView does not deliver the
          // full gesture to the content iframe.
          if (duration < 400) {
            if (widget.verticalPageNavigation) {
              // Short, clearly vertical (>60px, dx<50, ratio>2x) flick.
              if (dy.abs() > 60 && dx.abs() < 50 && dy.abs() > dx.abs() * 2) {
                if (dy < 0) {
                  widget.epubController.next();
                } else {
                  widget.epubController.prev();
                }
              }
            } else if (dx.abs() > 60 &&
                dy.abs() < 50 &&
                dx.abs() > dy.abs() * 2) {
              // Short, clearly horizontal (>60px, dy<50, ratio>2x) flick.
              if (dx < 0) {
                widget.epubController.next();
              } else {
                widget.epubController.prev();
              }
            }
          }
        }
        _swipeStartPos = null;
      },
      onPointerCancel: (event) {
        _pinch.cancel(event.pointer);
        _swipeStartPos = null;
      },
      child: webView,
    );

    return Container(
      decoration: widget.displaySettings?.theme?.backgroundDecoration,
      child: webView,
    );
  }

  /// Start monitoring selection state to ensure blocking persists
  void _startSelectionMonitoring() {
    _stopSelectionMonitoring(); // Stop any existing timer

    _selectionCheckTimer = Timer.periodic(const Duration(milliseconds: 200), (
      timer,
    ) {
      if (!mounted || webViewController == null) {
        timer.cancel();
        return;
      }

      // Check if selection still exists and re-apply blocking if needed
      webViewController
          ?.evaluateJavascript(source: 'checkSelectionAndReapplyBlocking()')
          .then((result) {
        // If selection no longer exists, stop monitoring
        if (result == 'no-selection') {
          _hasActiveSelection = false;
          _stopSelectionMonitoring();
          _blockGesturesWhenSelected(false);
        }
      });
    });
  }

  /// Stop monitoring selection state
  void _stopSelectionMonitoring() {
    _selectionCheckTimer?.cancel();
    _selectionCheckTimer = null;
  }

  @override
  void dispose() {
    _longPressDelayTimer?.cancel();
    _longPressSelectionTimer?.cancel();
    _stopSelectionMonitoring();
    super.dispose();
  }
}
