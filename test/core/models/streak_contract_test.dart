import 'package:aykitap/core/models/streak.dart';
import 'package:aykitap/core/localization/strings/streak_strings.dart';
import 'package:aykitap/core/models/tariff.dart';
import 'package:aykitap/modules/payment/subscription_plan_helpers.dart';
import 'package:aykitap/core/localization/strings/payment_strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'subscription rewards and rules use exact subscription_days, including 45 days',
      () {
    final reward = StreakReward.fromJson({
      'reward_type': 'SUBSCRIPTION',
      'subscription_days': 45,
      'month_count': null,
      'streak_day': 40
    });
    final rule = StreakRewardRule.fromJson({
      'reward_type': 'SUBSCRIPTION',
      'subscription_days': 45,
      'month_count': null,
      'day_count': 40,
      'is_repeating': false
    });
    expect(reward.durationDays, 45);
    expect(rule.durationDays, 45);
    expect(StreakStrings.streakInfo(15, [rule]), contains('45'));
    expect(
        StreakReward.fromJson({'reward_type': 'SUBSCRIPTION', 'month_count': 2})
            .durationDays,
        60);
  });
  test(
      'tariff label derives from day_count even when legacy month_count is inconsistent',
      () {
    final tariff = Tariff.fromJson(
        {'id': 1, 'day_count': 45, 'month_count': 1, 'price': 20});
    expect(subscriptionPlanLabel(tariff), PaymentStrings.planDaysGeneric(45));
  });
  test(
      'monthly raw seconds and batch backfill days are parsed without per-day rounding',
      () {
    final summary = StreakMonthSummary.fromJson({
      'month': '2026-12',
      'seconds': 119,
      'minutes': 1,
      'pages': 2,
      'days_met': 0
    });
    expect(summary.seconds, 119);
    final result = StreakReportResult.fromJson({
      'today': {
        'date': '2026-12-05',
        'seconds': 60,
        'minutes': 1,
        'pages': 1,
        'goal_met': false
      },
      'days': [
        {
          'date': '2026-12-04',
          'seconds': 900,
          'minutes': 15,
          'pages': 16,
          'goal_met': true
        }
      ],
      'backfill_days': 7,
      'current_streak': 29,
      'best_streak': 29,
      'rewards': [],
    });
    expect(result.days.single.seconds, 900);
    expect(result.backfillDays, 7);
  });
}
