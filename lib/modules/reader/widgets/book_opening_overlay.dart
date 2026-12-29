import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';
import '../../../core/localization/strings/reader_strings.dart';
import '../../../core/services/device_tier.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';

/// Book-opening screen: [book_reading_boy.json] plus a 0→100% readout.
///
/// Used both by [ReaderScreen] (while epub.js parses/paginates a book) and by
/// the PDF opener (while a text-layer PDF is classified and, on first open,
/// converted to its reflow EPUB) — same full-page look either way, rather
/// than a modal dialog floating over the previous screen.
///
/// The underlying load exposes no byte-level progress, so there's nothing
/// genuine to report — the percentage below is a timed ramp, not a
/// measurement. It eases up to 92% over ~3s and holds there for however long
/// the real load takes, then snaps to 100% the moment [loaded] actually turns
/// true, holds briefly so the number is readable, and calls [onDone].
class BookOpeningOverlay extends StatefulWidget {
  final Color bgColor;
  final bool loaded;
  final VoidCallback onDone;
  final VoidCallback? onStalled;

  const BookOpeningOverlay({
    super.key,
    required this.bgColor,
    required this.loaded,
    required this.onDone,
    this.onStalled,
  });

  @override
  State<BookOpeningOverlay> createState() => _BookOpeningOverlayState();
}

class _BookOpeningOverlayState extends State<BookOpeningOverlay>
    with SingleTickerProviderStateMixin {
  static const _rampCeiling = 0.92;
  static const _rampDuration = Duration(milliseconds: 3200);
  static const _finishDuration = Duration(milliseconds: 180);
  static const _holdAt100 = Duration(milliseconds: 100);
  static const _stallDuration = Duration(seconds: 20);

  late final AnimationController _controller;
  late Animation<double> _percent;
  Timer? _stallTimer;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _rampDuration);
    _percent = Tween<double>(begin: 0, end: _rampCeiling).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
    if (!widget.loaded && widget.onStalled != null) {
      // 92% is the ramp ceiling, not real download progress. Start the
      // warning only after it has stayed there for another 20 seconds.
      _stallTimer = Timer(_rampDuration + _stallDuration, () {
        if (mounted && !widget.loaded) widget.onStalled?.call();
      });
    }
    if (widget.loaded) _finish();
  }

  @override
  void didUpdateWidget(covariant BookOpeningOverlay old) {
    super.didUpdateWidget(old);
    if (widget.loaded && !old.loaded) _finish();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _stallTimer?.cancel();
    final start = _percent.value;
    _controller
      ..stop()
      ..duration = _finishDuration;
    _percent = Tween<double>(begin: start, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _controller.value = 0;
    await _controller.forward();
    await Future.delayed(_holdAt100);
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _stallTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tablet = MediaQuery.sizeOf(context).width >= 700;
    final isDark = widget.bgColor.computeLuminance() < 0.4;
    final fg = isDark ? Colors.white : Colors.black87;
    final fgMuted = isDark ? Colors.white54 : Colors.black45;

    return Container(
      color: widget.bgColor,
      child: Center(
        child: AnimatedBuilder(
          animation: _percent,
          builder: (context, _) {
            final shown = (_percent.value * 100).round().clamp(0, 100);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (AppMotion.reduceMotion(context))
                  SizedBox(
                    width: tablet ? 120 : 96,
                    height: tablet ? 120 : 96,
                    child: Icon(Icons.menu_book_rounded,
                        color: AppColors.primary, size: tablet ? 76 : 64),
                  )
                else
                  SizedBox(
                    width: DeviceTier.isLowEnd
                        ? (tablet ? 220 : 160)
                        : (tablet ? 340 : 280),
                    height: DeviceTier.isLowEnd
                        ? (tablet ? 220 : 160)
                        : (tablet ? 340 : 280),
                    child: Lottie.asset(
                      'assets/animations/book_reading_boy.json',
                      repeat: true,
                      frameRate:
                          DeviceTier.isLowEnd ? const FrameRate(15) : null,
                      fit: BoxFit.contain,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  '$shown%',
                  style: TextStyle(
                      color: fg,
                      fontSize: tablet ? 26 : 22,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 150,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: _percent.value,
                      minHeight: 5,
                      backgroundColor: fgMuted.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation(AppColors.primary),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  ReaderStrings.bookOpening,
                  style: TextStyle(color: fgMuted, fontSize: 14),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
