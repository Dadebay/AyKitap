import 'package:material_ui/material_ui.dart';
import '../../../core/localization/strings/author_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_controller.dart';

/// [CatalogAuthorDetailScreen]'s empty state — shown when the author has no
/// books in the catalogue.
class AuthorNoBooksState extends StatelessWidget {
  const AuthorNoBooksState({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.instance.isDark;
    final tablet = MediaQuery.sizeOf(context).width >= 700;
    return Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: tablet ? 280 : 220),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Image.asset(
                      isDark
                          ? 'assets/images/author_no_books_dark.webp'
                          : 'assets/images/author_no_books_light.webp',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AuthorStrings.noBooksYetTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.white,
                      fontSize: tablet ? 20 : 15.5,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  AuthorStrings.noBooksYetSubtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.grey2,
                      fontSize: tablet ? 16 : 13.5,
                      height: 1.4),
                ),
              ],
            )));
  }
}
