import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/navigation/app_hero_tags.dart';
import '../../../core/services/device_tier.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/network_cover_image.dart';

/// Pushes a reader with Aýkitap's calm signature transition.
///
/// When opened from a catalogue detail page, the cover flies to the centre,
/// opens on its spine like a real book, then dissolves into the reader. Other entry points
/// still receive the same subtle fade/scale transition without inventing a
/// fake cover. The reader child is kept stable behind the entrance layer so
/// PDF/EPUB initialization is never restarted by the animation.
Future<T?> pushReaderRoute<T>(
  BuildContext context, {
  required Widget reader,
  String? coverUrl,
  String? heroTag,
}) {
  final reduceMotion = AppMotion.reduceMotion(context) || DeviceTier.isLowEnd;
  final hasCover = !reduceMotion &&
      coverUrl != null &&
      coverUrl.isNotEmpty &&
      heroTag != null &&
      heroTag.isNotEmpty;

  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      // Reader children contain native WebViews. Keep them live instead of
      // capturing a platform-view snapshot during Android route transitions.
      allowSnapshotting: false,
      transitionDuration: reduceMotion ? AppMotion.instant : AppMotion.emphasis,
      reverseTransitionDuration:
          reduceMotion ? AppMotion.instant : AppMotion.standard,
      pageBuilder: (context, animation, secondaryAnimation) => _ReaderEntrance(
        coverUrl: hasCover ? coverUrl : null,
        heroTag: hasCover ? heroTag : null,
        child: reader,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.easeOut,
          reverseCurve: AppMotion.easeInOut,
        );
        if (reduceMotion) {
          return FadeTransition(opacity: curved, child: child);
        }
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.985, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// Runs after the hero flight, while the book itself is already loading
/// underneath.
const _bookOpenDuration = Duration(milliseconds: 800);

class _ReaderEntrance extends StatefulWidget {
  const _ReaderEntrance({
    required this.child,
    required this.coverUrl,
    required this.heroTag,
  });

  final Widget child;
  final String? coverUrl;
  final String? heroTag;

  @override
  State<_ReaderEntrance> createState() => _ReaderEntranceState();
}

class _ReaderEntranceState extends State<_ReaderEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  ModalRoute<Object?>? _route;

  @override
  void initState() {
    super.initState();
    if (widget.coverUrl != null && widget.heroTag != null) {
      _controller = AnimationController(
        vsync: this,
        duration: _bookOpenDuration,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller == null || _route != null) return;
    _route = ModalRoute.of(context);
    _route?.animation?.addStatusListener(_startWhenLanded);
    _startWhenLanded(_route?.animation?.status ?? AnimationStatus.completed);
  }

  /// Starts the opening once the cover has landed: creating the WebView drops
  /// frames during the flight, and a clock already running would skip it.
  void _startWhenLanded(AnimationStatus status) {
    // While the hero is being measured the route is offstage and reports
    // itself complete.
    if (!status.isCompleted || (_route?.offstage ?? false)) return;
    _route?.animation?.removeStatusListener(_startWhenLanded);
    _controller?.forward();
  }

  @override
  void dispose() {
    _route?.animation?.removeStatusListener(_startWhenLanded);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: widget.child),
        if (controller != null)
          IgnorePointer(
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                final exit = CurvedAnimation(
                  parent: controller,
                  curve: const Interval(0.72, 1, curve: Curves.easeOut),
                );
                return Opacity(
                  opacity: 1 - exit.value,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFF11131D)
                          .withValues(alpha: 0.92 * (1 - exit.value)),
                    ),
                    child: Center(
                      child: Transform.scale(
                        scale: 1 + (0.12 * exit.value),
                        child: child,
                      ),
                    ),
                  ),
                );
              },
              child: Hero(
                tag: widget.heroTag!,
                createRectTween: AppHeroTags.straightRectTween,
                flightShuttleBuilder: (
                  flightContext,
                  animation,
                  direction,
                  fromContext,
                  toContext,
                ) =>
                    FadeTransition(
                  opacity: animation.drive(
                    Tween<double>(begin: 0.82, end: 1),
                  ),
                  child: toContext.widget,
                ),
                child: _OpeningBook(
                    animation: controller, url: widget.coverUrl!),
              ),
            ),
          ),
      ],
    );
  }
}

/// The cover hinged on its left edge over a blank first page.
class _OpeningBook extends StatelessWidget {
  const _OpeningBook({required this.animation, required this.url});

  final Animation<double> animation;
  final String url;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: _ReaderCover(url: url),
      builder: (context, cover) {
        final open = const Interval(0, 0.8, curve: Curves.easeInOutCubic)
            .transform(animation.value);
        // Past edge-on the picture would show mirrored; by then it is a
        // sliver, so stop drawing it there.
        final angle = open * math.pi * 0.62;
        return Stack(children: [
          if (open > 0) const Positioned.fill(child: _FirstPage()),
          if (angle < math.pi / 2)
            Transform(
              alignment: Alignment.centerLeft,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0014)
                ..rotateY(angle),
              child: cover,
            )
          else
            Opacity(opacity: 0, child: cover),
        ]);
      },
    );
  }
}

class _FirstPage extends StatelessWidget {
  const _FirstPage();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(22, 34, 18, 24),
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          gradient: LinearGradient(
            colors: [Color(0xFFD9CDB8), Color(0xFFFBF5E9), Color(0xFFFFFBF3)],
            stops: [0, 0.14, 1],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final width in const [0.5, 1.0, 0.94, 1.0, 0.88, 0.97, 0.6])
              Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: FractionallySizedBox(
                  widthFactor: width,
                  child: const SizedBox(
                    height: 4,
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                      color: Color(0x33594A36),
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    )),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _ReaderCover extends StatelessWidget {
  const _ReaderCover({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        width: 152,
        height: 224,
        decoration: BoxDecoration(
          color: const Color(0xFF242632),
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 32,
              offset: Offset(0, 18),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: NetworkCoverImage(
          url: url,
          placeholder: (_) => const ColoredBox(color: Color(0xFF242632)),
        ),
      ),
    );
  }
}
