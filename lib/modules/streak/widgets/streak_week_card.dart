import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/strings/streak_strings.dart';
import '../../../core/services/streak_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/reading_day.dart';
import '../../../core/widgets/streak_week_row.dart';
import 'streak_month_calendar.dart';

/// [StreakScreen]'s "Bu hepde" card — the same week grid [ProfileScreen]'s
/// card shows, just bigger circles. A button in the header swaps the week
/// strip for a full-month calendar (this / last month) and back; the card
/// grows and shrinks with it.
class StreakWeekCard extends StatefulWidget {
  const StreakWeekCard({super.key});

  @override
  State<StreakWeekCard> createState() => _StreakWeekCardState();
}

class _StreakWeekCardState extends State<StreakWeekCard> {
  bool _monthly = false;
  bool _lastMonth = false;

  DateTime _today(StreakService streak) => streak.today?.date ?? readingDay();

  DateTime _selectedMonth(StreakService streak) {
    final today = _today(streak);
    return DateTime.utc(today.year, today.month - (_lastMonth ? 1 : 0));
  }

  /// History arrives 30 days at a time, newest first; page back until the
  /// picked month's 1st so every day of it can be drawn.
  void _ensureHistory() {
    final streak = StreakService.instance;
    streak.loadHistoryThrough(_selectedMonth(streak));
  }

  void _toggleView() {
    setState(() => _monthly = !_monthly);
    if (_monthly) _ensureHistory();
  }

  void _pickMonth(bool last) {
    setState(() => _lastMonth = last);
    _ensureHistory();
  }

  @override
  Widget build(BuildContext context) {
    final streak = context.watch<StreakService>();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _monthly
                    ? Row(
                        children: [
                          _Chip(
                              label: StreakStrings.thisMonth,
                              selected: !_lastMonth,
                              onTap: () => _pickMonth(false)),
                          const SizedBox(width: 6),
                          _Chip(
                              label: StreakStrings.lastMonth,
                              selected: _lastMonth,
                              onTap: () => _pickMonth(true)),
                        ],
                      )
                    : Text(StreakStrings.thisWeek,
                        style: TextStyle(
                            color: AppColors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
              ),
              TextButton.icon(
                onPressed: _toggleView,
                style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: AppColors.primary),
                icon: Icon(
                    _monthly
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18),
                label: Text(
                    _monthly ? StreakStrings.showWeekly : StreakStrings.showMonthly,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _monthly
                  ? StreakMonthCalendar(
                      key: ValueKey('month-$_lastMonth'),
                      month: _selectedMonth(streak),
                      days: streak.history,
                      today: _today(streak))
                  : StreakWeekRow(
                      key: const ValueKey('week'),
                      weekRead: streak.weekRead,
                      circleSize: 38,
                      todayDate: streak.today?.date),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            maxLines: 1,
            style: TextStyle(
                color: selected ? Colors.white : AppColors.grey2,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      ),
    );
  }
}
