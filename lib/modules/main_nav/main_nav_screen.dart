import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/layout/phone_safe_canvas.dart';
import '../../core/localization/app_locale.dart';
import '../../core/services/app_icon_service.dart';
import '../../core/services/deep_link_service.dart';
import '../../core/services/incoming_file_service.dart';
import '../../core/services/notification_permission_flow.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/app_buddy.dart';
import '../../core/widgets/buddy_picker.dart';
import '../../core/widgets/update_available_sheet.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../profile/profile_screen.dart';
import '../reader/views/reader_tab_screen.dart';
import '../search/search_screen.dart';
import 'widgets/wheel_nav_bar.dart';

class MainNavScreen extends StatefulWidget {
  /// The tab to display when entering the app shell. The default remains
  /// Home, while the offline screen can take the reader straight to Library.
  final int initialIndex;
  final int libraryInitialTabIndex;

  const MainNavScreen({
    super.key,
    this.initialIndex = 2,
    this.libraryInitialTabIndex = 0,
  })  : assert(initialIndex >= 0 && initialIndex < 5),
        assert(libraryInitialTabIndex >= 0 &&
            libraryInitialTabIndex < LibraryScreen.tabCount);

  @override
  State<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends State<MainNavScreen>
    with SingleTickerProviderStateMixin {
  // Tab order: Profile, Kitaplyk, Ana sayfa (centre — opens by default),
  // Çytalka (reader), Poisk. Must stay in lockstep with _icons in
  // WheelNavBar, which draws the wheel in this same order.
  static const _readerTabIndex = 3;
  late int _selectedIndex;
  late int _prevIndex;
  // A tab does not allocate its screen, controllers, images, or initial API
  // requests until the reader opens it for the first time.
  late final Set<int> _visitedTabs = {widget.initialIndex};
  // +1 → the new page slides in from the right (wheel spins forward);
  // -1 → in from the left. Kept in sync with the wheel's rotation direction.
  int _slideDir = 1;

  // Page widgets are cached (not rebuilt from a getter each frame): during
  // the slide the AnimatedBuilder ticks ~60fps, and re-creating heavy pages
  // like HomeScreen every tick would tank the framerate and make the
  // transition look like a freeze. Passing the *same* instances lets Flutter
  // skip rebuilding them, so only the cheap translation animates. Rebuilt on
  // theme/language change so AppColors and every screen's strings are re-read
  // — these tabs are never re-pushed via Navigator, so nothing else forces
  // them to notice AppLocale changing.
  late List<Widget> _pages = _buildPages();

  // Each tab is wrapped in PhoneSafeCanvas rather than the Stack as a whole:
  // FractionalTranslation (in _buildAnimatedBody) measures its *child's* own
  // size to compute the slide distance, and PhoneSafeCanvas's Align still
  // reports the full available size (it only centres a narrower column
  // *within* that space) — so the slide-in/out distance stays the true
  // window width on a wide window, not the capped content width.
  List<Widget> _buildPages() => [
        PhoneSafeCanvas(child: ProfileScreen(isActive: _selectedIndex == 0)),
        PhoneSafeCanvas(
            child:
                LibraryScreen(initialTabIndex: widget.libraryInitialTabIndex)),
        const PhoneSafeCanvas(child: HomeScreen()),
        const PhoneSafeCanvas(child: ReaderTabScreen()),
        const PhoneSafeCanvas(child: SearchScreen()),
      ];

  // Slides the outgoing page out and the incoming one in, matching the
  // wheel nav's turntable spin.
  late final AnimationController _pageCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  late final Animation<double> _pageAnim = CurvedAnimation(
    parent: _pageCtrl,
    curve: Curves.easeInOutCubic,
  );

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _prevIndex = widget.initialIndex;
    _pageCtrl.value = 1; // start settled (no transition on first frame)
    AppTheme.instance.addListener(_onRebuildNeeded);
    AppLocale.instance.addListener(_onRebuildNeeded);
    // Safe to start listening here: the app shell is up, so a cold-start
    // "Open with" file (Telegram, Files, mail, ...) has a Navigator to
    // push the reader into.
    IncomingFileService.instance.init();
    // Same reasoning for a cold-start aykitap://book/<id> deep link — and for
    // a tapped push campaign, which reaches DeepLinkService well before this
    // shell exists and waits there as a pending link until now.
    DeepLinkService.instance.init();
    // After the splash: iOS announces an icon change with an alert.
    // shortcut: checked once per launch; an app left open across 1 Dec or
    // 16 Jan switches on its next start.
    unawaited(syncAppIcon());
    _scheduleStartupPrompts();
  }

  /// Everything that opens over Home by itself, strictly one after another so
  /// no two ever stack: the notification explanation, the buddy choice, then
  /// the store update offer.
  ///
  /// Deliberately not on the first frame: nothing may land over the splash or
  /// the moment Home appears. See [NotificationPermissionFlow] for why the
  /// native prompt is gated behind an explanation at all.
  void _scheduleStartupPrompts() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(NotificationPermissionFlow.settleDelay);
      if (!mounted) return;
      await NotificationPermissionFlow.maybeShow(context);
      if (!mounted) return;
      await maybeShowBuddyPicker(context);
      await Future<void>.delayed(NotificationPermissionFlow.settleDelay);
      if (!mounted) return;
      await UpdateAvailableSheet.maybeShow(context);
    });
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    AppTheme.instance.removeListener(_onRebuildNeeded);
    AppLocale.instance.removeListener(_onRebuildNeeded);
    super.dispose();
  }

  void _onRebuildNeeded() => setState(() => _pages = _buildPages());

  // Shortest signed step around the ring of tabs — same logic the wheel uses
  // to decide which way to spin, so the page slide and the wheel agree.
  int _circularDir(int from, int to, int n) {
    var x = (to - from) % n;
    if (x < 0) x += n;
    return x <= n / 2 ? 1 : -1;
  }

  void _onTap(int index) {
    if (index == _selectedIndex) return;

    // Tabs stay mounted in the animated stack, so a focused field would keep
    // owning the keyboard after leaving Search unless focus is cleared here.
    FocusManager.instance.primaryFocus?.unfocus();

    if (index == _readerTabIndex) {
      _onReaderTap();
      return;
    }
    HapticFeedback.lightImpact();
    _switchTo(index);
  }

  void _switchTo(int index) {
    setState(() {
      _prevIndex = _selectedIndex;
      _slideDir = _circularDir(_selectedIndex, index, _pages.length);
      _selectedIndex = index;
      _visitedTabs.add(index);
      // Reconfigure only this cached widget on a tab switch. Its State and
      // scroll position survive, while didUpdateWidget can refresh the streak
      // when the already-mounted profile becomes visible again.
      _pages[0] =
          PhoneSafeCanvas(child: ProfileScreen(isActive: _selectedIndex == 0));
    });
    _pageCtrl.forward(from: 0);
  }

  // The wheel's centre "play" tap resumes straight into the last book at the
  // page it was left on — no intermediate "continue reading" card. Only
  // falls through to the reader tab (its empty state) when there's nothing
  // to resume.
  Future<void> _onReaderTap() async {
    HapticFeedback.lightImpact();
    final opened = await openLastReadBook(context);
    if (opened || !mounted) return;
    _switchTo(_readerTabIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      extendBody: true,
      body: Stack(fit: StackFit.expand, children: [
        _buildAnimatedBody(),
        // Not over the keyboard: it would stand on top of what is typed.
        if (MediaQuery.viewInsetsOf(context).bottom == 0)
          AppBuddy(bottomInset: WheelNavBar.clearance(context)),
      ]),
      bottomNavigationBar: WheelNavBar(
        selectedIndex: _selectedIndex,
        onTap: _onTap,
      ),
    );
  }

  Widget _buildAnimatedBody() {
    return AnimatedBuilder(
      animation: _pageAnim,
      builder: (context, _) {
        final t = _pageAnim.value;
        // ONE stable structure for every state: all pages live permanently
        // in the same Positioned.fill slots (built once, kept alive like an
        // IndexedStack). Only each page's horizontal translation changes —
        // a paint-only transform — so no page is ever rebuilt or disposed
        // mid-navigation. That keeps heavy pages like HomeScreen from
        // re-building on each transition, which is what caused the stutter.
        return Stack(
          fit: StackFit.expand,
          children: List.generate(_pages.length, (i) {
            if (!_visitedTabs.contains(i)) return const SizedBox.shrink();
            double dx;
            if (i == _selectedIndex) {
              dx =
                  _slideDir * (1 - t); // incoming: from the _slideDir side to 0
            } else if (i == _prevIndex && t < 1.0) {
              dx = -_slideDir * t; // outgoing: 0 → off the opposite side
            } else {
              dx = 2.0; // parked off-screen (clipped away, invisible)
            }
            // Parked pages stay mounted *and laid out* (so a switch doesn't
            // pay a full layout on its first frame) but their tickers —
            // shimmer, banner autoplay, flame — are paused while off
            // screen, so they cost nothing until shown again.
            final onScreen =
                i == _selectedIndex || (i == _prevIndex && t < 1.0);
            return Positioned.fill(
              child: TickerMode(
                enabled: onScreen,
                child: FractionalTranslation(
                  translation: Offset(dx, 0),
                  child: IgnorePointer(
                    ignoring: i != _selectedIndex,
                    // Own compositing layer: while the page slides, the
                    // engine just moves the cached layer instead of
                    // re-recording the whole page's paint every frame.
                    child: RepaintBoundary(child: _pages[i]),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
