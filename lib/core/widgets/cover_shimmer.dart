import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Shown while a book cover downloads: the app's name on a still tile, with
/// light sweeping through the letters only.
class CoverShimmer extends StatelessWidget {
  const CoverShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final name = Text(
      'Aýkitap',
      style: TextStyle(
        color: AppColors.grey3,
        fontWeight: FontWeight.w800,
        // Hero flights draw this outside any Material.
        decoration: TextDecoration.none,
      ),
    );
    return ColoredBox(
      color: AppColors.card,
      // Decorative: a screen reader would otherwise say it for every cover.
      child: ExcludeSemantics(
        child: Center(
          child: FractionallySizedBox(
            widthFactor: 0.7,
            child: FittedBox(
              child: AppMotion.reduceMotion(context)
                  ? name
                  : Shimmer.fromColors(
                      baseColor: AppColors.grey3,
                      highlightColor: AppColors.white,
                      child: name,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
