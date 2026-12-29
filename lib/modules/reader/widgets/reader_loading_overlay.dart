import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';
import '../../../core/services/device_tier.dart';
import '../../../core/theme/app_motion.dart';

/// The plain "book_reading_boy" loading animation plus a status line, shown
/// full-screen while the PDF/CBZ readers unpack or open their file. Distinct
/// from [BookOpeningOverlay] (the EPUB reader's animated 0→100% ramp) —
/// PDF/CBZ extraction exposes no comparable progress to ramp toward, so this
/// is the simpler, static version the two of them used to duplicate inline.
class ReaderLoadingOverlay extends StatelessWidget {
  final Color backgroundColor;
  final bool isDarkSurface;
  final String message;

  const ReaderLoadingOverlay({
    super.key,
    required this.backgroundColor,
    required this.isDarkSurface,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final tablet = MediaQuery.sizeOf(context).width >= 700;
    return Positioned.fill(
      child: ColoredBox(
        color: backgroundColor,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (AppMotion.reduceMotion(context))
                SizedBox(
                  width: tablet ? 120 : 96,
                  height: tablet ? 120 : 96,
                  child: const Icon(Icons.menu_book_rounded,
                      color: Color(0xFF7C6CFF), size: 64),
                )
              else
                SizedBox(
                  width: DeviceTier.isLowEnd
                      ? (tablet ? 200 : 148)
                      : (tablet ? 300 : 240),
                  height: DeviceTier.isLowEnd
                      ? (tablet ? 200 : 148)
                      : (tablet ? 300 : 240),
                  child: Lottie.asset(
                    'assets/animations/book_reading_boy.json',
                    repeat: true,
                    frameRate: DeviceTier.isLowEnd ? const FrameRate(15) : null,
                    fit: BoxFit.contain,
                  ),
                ),
              Text(
                message,
                style: TextStyle(
                  color: isDarkSurface ? Colors.white70 : Colors.black54,
                  fontSize: tablet ? 16 : 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
