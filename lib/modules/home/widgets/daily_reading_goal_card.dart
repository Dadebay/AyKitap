import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/strings/home_strings.dart';
import '../../../core/navigation/app_navigator.dart';
import '../../../core/services/daily_reading_goal_service.dart';
import '../../../core/services/streak_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../library/library_screen.dart';
import '../../reader/views/reader_tab_screen.dart';

class DailyReadingGoalCard extends StatelessWidget {
  const DailyReadingGoalCard({super.key});

  Future<void> _continue(BuildContext context) async {
    final opened = await openLastReadBook(context);
    if (!opened && context.mounted) context.push(const LibraryScreen());
  }

  @override
  Widget build(BuildContext context) {
    final goal = context.watch<DailyReadingGoalService>();
    final streakDays = context.watch<StreakService>().currentStreak;
    final target = DailyReadingGoalService.targetSeconds ~/ 60;
    final minutes = goal.secondsToday ~/ 60;
    final done = goal.completed;
    final radius = BorderRadius.circular(12);
    final label = done
        ? HomeStrings.dailyReadingGoalDone
        : HomeStrings.dailyReadingGoalLabel;

    // A slim pill that fills from the left like a volume / brightness
    // slider: the fill is the day's progress, the text sits on top of it.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: () => _continue(context),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              borderRadius: radius,
              color: AppColors.surface,
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: goal.progress),
                      duration: AppMotion.reduceMotion(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      builder: (context, progress, _) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primary.withValues(alpha: 0.30),
                                  AppColors.primary.withValues(alpha: 0.55),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          // Flat tinted badge instead of a bare glyph, so the
                          // icon reads as part of the card.
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: HugeIcon(
                                icon: done
                                    ? HugeIcons.strokeRoundedTick02
                                    : HugeIcons.strokeRoundedTarget01,
                                size: 17,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textHeightBehavior: const TextHeightBehavior(
                                applyHeightToFirstAscent: false,
                                applyHeightToLastDescent: false,
                              ),
                              style: TextStyle(
                                color: AppColors.white,
                                height: 1.0,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$minutes ${HomeStrings.minutesShort} / $target ${HomeStrings.minutesShort}',
                            style: TextStyle(
                              color: AppColors.grey1,
                              height: 1.0,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(Icons.local_fire_department_rounded,
                              size: 16, color: AppColors.primary),
                          const SizedBox(width: 2),
                          Text(
                            '$streakDays',
                            style: TextStyle(
                              color: AppColors.white,
                              height: 1.0,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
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
