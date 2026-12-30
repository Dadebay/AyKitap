import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/strings/buddy_strings.dart';
import '../../modules/book_detail/catalog_book_detail_screen.dart';
import '../models/library_book.dart';
import '../navigation/app_navigator.dart';
import '../network/api_config.dart';
import '../services/app_prefs.dart';
import '../services/buddy_book_service.dart';
import '../services/buddy_care.dart';
import '../services/buddy_memory.dart';
import '../services/favorites_sync_service.dart';
import '../services/local_notifications_service.dart';
import '../services/device_tier.dart';
import 'buddy_brain.dart';
import 'buddy_furniture.dart';
import 'buddy_painter.dart';
import 'network_cover_image.dart';

/// Both are picked on [BuddyScreen] and loaded from [AppPrefs] when the buddy
/// first shows.
final ValueNotifier<bool> buddyEnabled = ValueNotifier<bool>(true);
final ValueNotifier<BuddyKind> buddyKind =
    ValueNotifier<BuddyKind>(BuddyKind.pompom);

Future<void> setBuddyEnabled(bool value) {
  buddyEnabled.value = value;
  return AppPrefs.setBuddyEnabled(value);
}

Future<void> setBuddyKind(BuddyKind value) {
  buddyKind.value = value;
  return AppPrefs.setBuddyKind(value.name);
}

Future<void> loadBuddy() async {
  final enabled = await AppPrefs.isBuddyEnabled();
  final kind = await AppPrefs.getBuddyKind();
  buddyEnabled.value = enabled;
  buddyKind.value = BuddyKind.values.asNameMap()[kind] ?? BuddyKind.pompom;
}

/// When someone who was last here at [seen] is told that the buddy misses
/// them: the fourth evening.
@visibleForTesting
DateTime buddyReminderTime(DateTime seen) =>
    DateTime(seen.year, seen.month, seen.day + 4, 19);

/// Starts the wait over. Every visit does, so only a reader who stays away
/// gets to see it.
Future<void> _remindLater() async {
  try {
    if (buddyEnabled.value &&
        DeviceTier.canShowBuddy &&
        await AppPrefs.isNotificationsEnabled()) {
      await LocalNotificationsService.instance.scheduleReminder(
          buddyReminderTime(DateTime.now()),
          BuddyStrings.reminderTitle(buddyKind.value),
          BuddyStrings.reminderBody);
    } else {
      await LocalNotificationsService.instance.cancelReminder();
    }
  } catch (error) {
    debugPrint('Buddy reminder not set: $error');
  }
}

/// A fluffy little creature in the logo's colours that wanders over the main
/// tabs. Only its own body takes touches; everything around it stays usable.
class AppBuddy extends StatefulWidget {
  const AppBuddy({super.key, required this.bottomInset});

  /// Height of the nav bar it walks on.
  final double bottomInset;

  static const size = Size(72, 92);

  @override
  State<AppBuddy> createState() => _AppBuddyState();
}

class _AppBuddyState extends State<AppBuddy> with WidgetsBindingObserver {
  final _brain = BuddyBrain();
  final _time = ValueNotifier<double>(0);

  // A timer, not a Ticker: at the screen's full rate this small thing alone
  // kept a CPU core busy for as long as the app was open.
  Timer? _timer;
  bool _inFront = true;
  String? _line;
  double _lineUntil = 0;

  final _memory = BuddyMemory.instance;
  final _care = BuddyCare.instance;
  bool _careKnown = false;
  BuddyPick? _pick; // the recommendation card, while it is up
  int? _bookDay; // the day it was last recommended
  bool _bookDayLoaded = false;
  bool _tapShowsBook = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    buddyEnabled.addListener(_sync);
    buddyKind.addListener(_sync);
    _brain.onEvent = _onEvent;
    FavoritesSyncService.instance.addListener(_likesChanged);
    _care.addListener(_onCare);
    loadBuddy().then((_) => _remindLater());
    AppPrefs.getBuddyBookDay().then((day) {
      _bookDay = day;
      _bookDayLoaded = true;
    });
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  void _likesChanged() => _memory.refresh(likesChanged: true);

  void _onCare() {
    final neglect = _care.neglect;
    final outfits = _care.outfits;
    final better = neglect < _brain.neglect;
    final dressed = outfits > _brain.outfits;
    final worse = neglect > _brain.neglect;
    _brain
      ..neglect = neglect
      ..outfits = outfits;
    final first = !_careKnown;
    _careKnown = true;
    if (first ? neglect == 0 : !better && !dressed && !worse) return;
    if (worse) return _say(BuddyStrings.needs(neglect));
    _brain.poke();
    _say(dressed ? BuddyStrings.newOutfit : BuddyStrings.healed(neglect));
  }

  void _onPointer(PointerEvent event) => _brain.stir();

  bool get _shown =>
      buddyEnabled.value &&
      DeviceTier.canShowBuddy &&
      !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inFront = state == AppLifecycleState.resumed;
    if (_inFront) {
      _care.refresh(); // perhaps a new day
      _remindLater();
    }
    _schedule();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _schedule();
    // Also on the way back from a page where the name or a book changed.
    if (_shown && TickerMode.valuesOf(context).enabled) {
      _memory.refresh();
      _care.refresh();
    }
  }

  void _sync() {
    setState(_schedule);
    _remindLater();
  }

  /// Keeps the frames coming while it can be seen, only as fast as what it is
  /// doing needs. TickerMode is off while another page covers this one.
  void _schedule() {
    _timer?.cancel();
    if (!_shown || !_inFront || !TickerMode.valuesOf(context).enabled) return;
    final ms = switch (_brain.mood) {
      BuddyMood.hop || BuddyMood.held || BuddyMood.fly => 16,
      BuddyMood.walk ||
      BuddyMood.cheer ||
      BuddyMood.dizzy ||
      BuddyMood.sulk =>
        33,
      _ => 83,
    };
    _timer = Timer(Duration(milliseconds: ms), () {
      _onFrame(ms / 1000);
      _schedule();
    });
  }

  void _onFrame(double dt) {
    _brain.tick(dt);
    _time.value += dt;
    if (_brain.untouched > BuddyBrain.settleAfter &&
        _bookDayLoaded &&
        _brain.canFetch &&
        _bookDay != buddyDay() &&
        ModalRoute.isCurrentOf(context) != false &&
        _memory.today != null) {
      _bookDay = buddyDay(); // once a day, even if it gets interrupted
      _brain.fetchBook(forReader: true);
    }
    if (_brain.mood == BuddyMood.show && _pick == null) _showBook();
    if (_brain.mood != BuddyMood.show && _pick != null) {
      setState(() => _pick = null);
    }
    if (_line != null && _time.value > _lineUntil) {
      setState(() => _line = null);
    }
  }

  void _showBook() {
    final pick = _memory.today;
    if (pick == null) return _brain.poke();
    AppPrefs.setBuddyBookDay(_bookDay = buddyDay());
    setState(() {
      _pick = pick;
      _line = null;
    });
  }

  void _openBook(LibraryBook book) {
    _brain.poke();
    setState(() => _pick = null);
    final image = book.image;
    context.pushFade(CatalogBookDetailScreen(
      bookId: book.id,
      initialCoverUrl: image != null && image.isNotEmpty
          ? ApiConfig.resolveImageUrl(image)
          : null,
    ));
  }

  void _onTap() {
    HapticFeedback.lightImpact();
    if (_brain.isDizzy) return;
    if (_brain.mood == BuddyMood.sulk) return _brain.pet();
    // Today's book and small talk take turns.
    if (_tapShowsBook && _memory.today != null) {
      _tapShowsBook = false;
      _brain.present();
      return _showBook();
    }
    _tapShowsBook = true;
    if (_brain.neglect > 0) return _say(BuddyStrings.needs(_brain.neglect));
    _brain.poke();
    _schedule();
    final random = math.Random();
    final liked = _memory.liked;
    final lines = BuddyStrings.lines(
      name: _memory.name,
      liked: liked.isEmpty ? null : liked[random.nextInt(liked.length)].name,
      reading: _memory.reading?.title,
    )..remove(_line);
    _say(lines[random.nextInt(lines.length)]);
  }

  void _say(String line) => setState(() {
        _line = line;
        _lineUntil = _time.value + 2.8;
      });

  void _onEvent(BuddyEvent event) {
    if (event == BuddyEvent.hit) HapticFeedback.mediumImpact();
    _say(switch (event) {
      BuddyEvent.hit => BuddyStrings.ouch,
      BuddyEvent.dizzy => BuddyStrings.dizzy,
      BuddyEvent.sulk => BuddyStrings.sulking(_memory.name),
      BuddyEvent.petted => BuddyStrings.petMore,
      BuddyEvent.forgiven => BuddyStrings.forgiven,
    });
  }

  void _onGrab(DragStartDetails _) {
    HapticFeedback.selectionClick();
    _brain.grab();
    setState(() => _line = null);
    _schedule();
  }

  @override
  void dispose() {
    _care.removeListener(_onCare);
    buddyEnabled.removeListener(_sync);
    buddyKind.removeListener(_sync);
    FavoritesSyncService.instance.removeListener(_likesChanged);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    final shelfY = MediaQuery.paddingOf(context).top + 118;
    return RepaintBoundary(child: LayoutBuilder(builder: (context, box) {
      final height = box.maxHeight - widget.bottomInset;
      if (height < 160) return const SizedBox.shrink();
      _brain.resize(Size(box.maxWidth, height), shelfY: shelfY);
      final body = ExcludeSemantics(
        child: GestureDetector(
          onTap: _onTap,
          onPanStart: _onGrab,
          onPanUpdate: (details) => _brain.drag(details.delta),
          onPanEnd: (details) =>
              _brain.release(details.velocity.pixelsPerSecond),
          onPanCancel: () => _brain.release(Offset.zero),
          child: RepaintBoundary(
            child: CustomPaint(
                size: AppBuddy.size,
                painter: BuddyPainter(buddyKind.value, _brain, _time)),
          ),
        ),
      );
      return AnimatedBuilder(
        animation: _time,
        child: body,
        builder: (_, child) {
          final feet = _brain.feet;
          final line = _line;
          final pick = _pick;
          // Under the buddy when it is up at the shelf.
          final below = feet.dy < height / 2;
          return Stack(children: [
            if (_brain.shelf > 0)
              Positioned(
                left: (_brain.shelf - 1) * BuddyShelf.size.width,
                top: shelfY - BuddyShelf.boardY,
                child: IgnorePointer(child: BuddyShelf(taken: _brain.carrying)),
              ),
            if (_brain.bed > 0) _bed(height, blanket: false),
            Positioned(
              // Keyed: shelf and bed come and go around it, and a drag has
              // to survive that.
              key: const ValueKey('buddy'),
              left: feet.dx - AppBuddy.size.width / 2,
              top: feet.dy - AppBuddy.size.height,
              child: child!,
            ),
            if (_brain.bed > 0) _bed(height, blanket: true),
            if (pick != null || line != null)
              Positioned(
                left: 12,
                right: 12,
                top: below ? feet.dy + 8 : null,
                bottom: below
                    ? null
                    : box.maxHeight - feet.dy + AppBuddy.size.height - 8,
                // Leans towards the buddy without leaving the screen.
                child: Align(
                  alignment: Alignment(
                      (feet.dx / box.maxWidth * 2 - 1).clamp(-1, 1), 0),
                  child: pick != null
                      ? _BookCard(pick,
                          name: _memory.name, onTap: () => _openBook(pick.book))
                      : IgnorePointer(
                          child: ExcludeSemantics(child: _Bubble(line!))),
                ),
              ),
          ]);
        },
      );
    }));
  }

  Widget _bed(double ground, {required bool blanket}) => Positioned(
        left: 4 + (_brain.bed - 1) * (BuddyBed.size.width + 4),
        top: ground - BuddyBed.size.height + 6,
        child: BuddyBed(blanket: blanket),
      );
}

/// Today's recommendation: a tap opens the book.
class _BookCard extends StatelessWidget {
  const _BookCard(this.pick, {required this.name, required this.onTap});
  final BuddyPick pick;
  final String? name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final book = pick.book;
    final image = book.image;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: _Pop(
          id: book.id,
          maxWidth: 270,
          padding: const EdgeInsets.all(10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (image != null && image.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: NetworkCoverImage(
                  url: ApiConfig.resolveImageUrl(image),
                  width: 50,
                  height: 74,
                  placeholder: (_) =>
                      const ColoredBox(color: Color(0xFFFFD07A)),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(BuddyStrings.bookOfTheDay(name),
                      style: const TextStyle(
                          color: Color(0xFF7639E6),
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(book.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: _ink,
                          fontSize: 14,
                          height: 1.2,
                          fontWeight: FontWeight.w700)),
                  if (book.authorNames.isNotEmpty)
                    Text(book.authorNames,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xFF5B6382), fontSize: 12)),
                  if (pick.because case final title?) ...[
                    const SizedBox(height: 4),
                    Text(BuddyStrings.because(title),
                        style: const TextStyle(
                            color: Color(0xFF5B6382),
                            fontSize: 11.5,
                            height: 1.25)),
                  ],
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

const _ink = Color(0xFF0D1B4A);

class _Bubble extends StatelessWidget {
  const _Bubble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => _Pop(
        id: text,
        maxWidth: 210,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Text(text,
            style: const TextStyle(
                color: _ink, fontSize: 13, fontWeight: FontWeight.w600)),
      );
}

/// The white balloon both of them sit in; a new [id] pops up afresh.
class _Pop extends StatelessWidget {
  const _Pop({
    required this.id,
    required this.maxWidth,
    required this.padding,
    required this.child,
  });
  final Object id;
  final double maxWidth;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(id),
        tween: Tween(begin: 0.7, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        builder: (_, scale, child) => Transform.scale(
            scale: scale, alignment: Alignment.bottomCenter, child: child),
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 12,
                  offset: Offset(0, 4)),
            ],
          ),
          child: child,
        ),
      );
}
