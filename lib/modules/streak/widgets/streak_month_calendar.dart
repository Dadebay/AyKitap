import 'package:material_ui/material_ui.dart';
import '../../../core/localization/strings/common_strings.dart';
import '../../../core/localization/strings/streak_strings.dart';
import '../../../core/models/streak.dart';
import '../../../core/theme/app_colors.dart';

/// One month as a Monday-first calendar: a flame disc on every day whose
/// reading goal was met, a ring on today, dimmed numbers for days still to
/// come. [days] is whatever history has been loaded; a day missing from it
/// simply counts as "not read".
class StreakMonthCalendar extends StatelessWidget {
  final DateTime month;
  final List<StreakDay> days;
  final DateTime today;

  const StreakMonthCalendar(
      {super.key,
      required this.month,
      required this.days,
      required this.today});

  @override
  Widget build(BuildContext context) {
    final first = DateTime.utc(month.year, month.month);
    final daysInMonth = DateTime.utc(month.year, month.month + 1, 0).day;
    final met = <int>{
      for (final d in days)
        if (d.goalMet && d.date.year == month.year && d.date.month == month.month)
          d.date.day,
    };
    final todayDay = DateTime.utc(today.year, today.month, today.day);
    final letters = CommonStrings.weekdayLetters;
    final leading = first.weekday - 1;
    final cells = leading + daysInMonth;
    final rows = (cells / 7).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${StreakStrings.month(month.month)} ${month.year}',
                  style: TextStyle(
                      color: AppColors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
            ),
            Text('🔥 ${met.length}',
                style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(letters[i],
                      style: TextStyle(
                          color: AppColors.grey2,
                          fontSize: 11,
                          fontWeight: FontWeight.w500)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _cell(r * 7 + c - leading + 1, daysInMonth,
                      met, todayDay)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cell(int day, int daysInMonth, Set<int> met, DateTime todayDay) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 34);
    final date = DateTime.utc(month.year, month.month, day);
    final read = met.contains(day);
    final isToday = date == todayDay;
    final isFuture = date.isAfter(todayDay);
    return Center(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: read ? AppColors.primary : AppColors.surface,
          shape: BoxShape.circle,
          border: isToday
              ? Border.all(color: AppColors.primary, width: 2)
              : (read ? null : Border.all(color: AppColors.border)),
        ),
        child: read
            ? const Text('🔥', style: TextStyle(fontSize: 16))
            : Text('$day',
                style: TextStyle(
                    color: isFuture ? AppColors.grey3 : AppColors.grey2,
                    fontSize: 11.5,
                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w500)),
      ),
    );
  }
}
