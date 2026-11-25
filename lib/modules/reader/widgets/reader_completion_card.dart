import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/localization/strings/reader_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';

/// Shown on the final page without replacing the book's content.
class ReaderCompletionCard extends StatefulWidget {
  const ReaderCompletionCard({
    super.key,
    required this.onHome,
    required this.onShelf,
  });

  final Future<void> Function() onHome;
  final Future<void> Function() onShelf;

  @override
  State<ReaderCompletionCard> createState() => _ReaderCompletionCardState();
}

class _ReaderCompletionCardState extends State<ReaderCompletionCard> {
  bool _leaving = false;

  Future<void> _leave(Future<void> Function() action) async {
    if (_leaving) return;
    setState(() => _leaving = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduceMotion(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          // Eases in (fade + slight rise) so it reads as a reward arriving,
          // not as a dialog snapping over the page.
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: reduce ? 1 : 0, end: 1),
            duration: reduce ? Duration.zero : const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                  offset: Offset(0, (1 - t) * 18), child: child),
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              decoration: BoxDecoration(
                color: const Color(0xFF242433),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF2E2E42)),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 28,
                      offset: Offset(0, 12)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: HugeIcon(
                          icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                          color: AppColors.primary,
                          size: 34),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    ReaderStrings.completionTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ReaderStrings.completionSubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF9191A4),
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _leaving ? null : () => _leave(widget.onShelf),
                      icon: const HugeIcon(
                          icon: HugeIcons.strokeRoundedBookOpen01,
                          color: Colors.white,
                          size: 19),
                      label: Text(ReaderStrings.completionShelf),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        textStyle: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: TextButton.icon(
                      onPressed: _leaving ? null : () => _leave(widget.onHome),
                      icon: const HugeIcon(
                          icon: HugeIcons.strokeRoundedHome01,
                          color: Color(0xFFE4E4EF),
                          size: 18),
                      label: Text(ReaderStrings.completionHome),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFE4E4EF),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        textStyle: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
