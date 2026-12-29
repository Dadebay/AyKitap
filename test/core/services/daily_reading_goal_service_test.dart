import 'package:aykitap/core/services/daily_reading_goal_service.dart';
import 'package:aykitap/core/utils/reading_day.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DailyReadingGoalService.instance.resetForTest();
  });

  test('preserves today goal stored with the old unpadded date', () async {
    final oldDay = readingDayKey().split('-').map(int.parse).join('-');
    SharedPreferences.setMockInitialValues({
      'daily_reading_goal_day': oldDay,
      'daily_reading_goal_seconds': 899,
    });
    final goal = DailyReadingGoalService.instance;
    await goal.load();
    expect(goal.secondsToday, 899);
    await goal.record(1);
    expect(goal.completed, isTrue);
  });

  test('backend goal and exact today total reconcile and survive restart',
      () async {
    final goal = DailyReadingGoalService.instance;
    await goal.reconcileServer(goalMinutes: 20, seconds: 1199);
    expect(DailyReadingGoalService.targetSeconds, 1200);
    expect(goal.completed, isFalse);
    goal.resetForTest();
    await goal.load();
    expect(DailyReadingGoalService.targetSeconds, 1200);
    expect(goal.secondsToday, 1199);
    await goal.record(1);
    expect(goal.completed, isTrue);
  });

  test('reading time reaches the local fifteen minute goal and persists',
      () async {
    SharedPreferences.setMockInitialValues({});
    final goal = DailyReadingGoalService.instance;
    await goal.load();

    await goal.record(4 * 60);
    expect(goal.completed, isFalse);
    expect(goal.progress, closeTo(4 / 15, 0.001));

    await goal.record(6 * 60);
    expect(goal.secondsToday, 10 * 60);
    expect(goal.completed, isFalse);
    expect(goal.progress, closeTo(2 / 3, 0.001));

    await goal.record(5 * 60);
    expect(goal.secondsToday, 15 * 60);
    expect(goal.completed, isTrue);
    expect(goal.progress, 1.0);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('daily_reading_goal_seconds'), 15 * 60);
  });
}
