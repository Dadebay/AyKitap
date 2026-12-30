import 'dart:math' as math;

import 'package:aykitap/core/localization/strings/buddy_strings.dart';
import 'package:aykitap/core/models/collection.dart';
import 'package:aykitap/core/models/library_book.dart';
import 'package:aykitap/core/services/app_prefs.dart';
import 'package:aykitap/core/services/buddy_book_service.dart';
import 'package:aykitap/core/services/buddy_care.dart';
import 'package:aykitap/core/services/buddy_memory.dart';
import 'package:aykitap/core/services/daily_reading_goal_service.dart';
import 'package:aykitap/core/services/device_tier.dart';
import 'package:aykitap/core/services/home_data_service.dart';
import 'package:aykitap/core/widgets/app_buddy.dart';
import 'package:aykitap/core/widgets/buddy_brain.dart';
import 'package:aykitap/core/widgets/buddy_painter.dart';
import 'package:aykitap/core/widgets/buddy_picker.dart';
import 'package:aykitap/modules/profile/buddy_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('is offered from 4 GB phones up', () {
    expect(DeviceTier.hasRamForBuddy(2850), isFalse); // sold as 3 GB
    expect(DeviceTier.hasRamForBuddy(3600), isTrue); // sold as 4 GB
    expect(DeviceTier.hasRamForBuddy(5456), isTrue); // sold as 6 GB
    expect(DeviceTier.hasRamForBuddy(null), isTrue);
  });

  Map<BuddyMood, int> live(BuddyBrain brain, int seconds,
      {bool touched = false}) {
    final frames = {for (final mood in BuddyMood.values) mood: 0};
    for (var i = 0; i < 60 * seconds; i++) {
      if (touched && i % 120 == 0) brain.stir();
      brain.tick(1 / 60);
      frames[brain.mood] = frames[brain.mood]! + 1;
      if (brain.mood == BuddyMood.sleep) {
        expect(brain.feet.dx, BuddyBrain.bedX);
        expect(brain.bed, greaterThan(0.9));
      }
      expect(brain.feet.dx, inInclusiveRange(40, 350));
      expect(brain.feet.dy, inInclusiveRange(100, 700));
    }
    return frames;
  }

  test('strolls while the app is in use, reads and naps when left alone', () {
    const area = Size(390, 700);
    final busy =
        live(BuddyBrain(math.Random(7))..resize(area), 900, touched: true);
    final alone = live(BuddyBrain(math.Random(7))..resize(area), 900);

    expect(busy[BuddyMood.walk], greaterThan(busy[BuddyMood.read]!));
    expect(busy[BuddyMood.pick], 0);
    expect(alone[BuddyMood.read], greaterThan(alone[BuddyMood.walk]!));
    expect(alone[BuddyMood.sleep], greaterThan(busy[BuddyMood.sleep]!));
    expect(alone[BuddyMood.pick], greaterThan(0));
    expect(alone[BuddyMood.show], 0);
  });

  test('brings the reader a book from the shelf', () {
    final brain = BuddyBrain(math.Random(7))
      ..resize(const Size(390, 700), shelfY: 150)
      ..fetchBook(forReader: true);
    final seen = <BuddyMood>[];
    var top = 700.0;
    while (seen.lastOrNull != BuddyMood.show) {
      brain.tick(1 / 60);
      top = math.min(top, brain.feet.dy);
      if (seen.lastOrNull != brain.mood) seen.add(brain.mood);
      expect(seen.length, lessThan(6));
    }
    expect(
        seen, [BuddyMood.hop, BuddyMood.pick, BuddyMood.hop, BuddyMood.show]);
    expect(top, lessThanOrEqualTo(150));
    expect(brain.feet.dy, 700);
    expect(brain.carrying, isTrue);
  });

  test('recommends every unfinished book once before repeating', () {
    LibraryBook book(int id, [double? progress]) =>
        LibraryBook(id: id, name: '$id', progress: progress);
    final home = HomeDataService.forTesting(
        fetchCollections: () async => [], fetchBanners: () async => [])
      ..debugSeedForTesting(collections: [
        Collection(
            id: 1,
            type: CollectionType.book,
            cardType: CollectionCardType.card1,
            name: '',
            books: [book(1), book(2), book(3), book(4, 100)]),
      ]);
    final picks = [
      for (var day = 1; day <= 3; day++)
        buddyBookOfTheDay(now: DateTime(2027, 1, day, 23), home: home)!.id
    ];
    expect(picks.toSet(), {1, 2, 3});
    expect(buddyBookOfTheDay(now: DateTime(2027, 1, 1, 6), home: home)!.id,
        picks.first);
  });

  testWidgets('recommends by itself once a day when left alone',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    HomeDataService.instance.debugSeedForTesting(collections: const [
      Collection(
          id: 1,
          type: CollectionType.book,
          cardType: CollectionCardType.card1,
          name: '',
          books: [LibraryBook(id: 5, name: 'Görogly')]),
    ]);
    addTearDown(HomeDataService.instance.debugResetForTesting);
    Future<int> cardsInHalfAMinute() async {
      var cards = 0;
      await tester.pumpWidget(MaterialApp(
          home: Stack(
              key: UniqueKey(),
              fit: StackFit.expand,
              children: const [AppBuddy(bottomInset: 100)])));
      var up = false;
      for (var i = 0; i < 800; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final now = find.text('Görogly').evaluate().isNotEmpty;
        if (now && !up) cards++;
        up = now;
      }
      expect(up, isFalse, reason: 'the card leaves by itself');
      return cards;
    }

    expect(await cardsInHalfAMinute(), 1);
    expect(await cardsInHalfAMinute(), 0); // app reopened the same day
    expect(tester.takeException(), isNull);
  });

  test('knocked about it sulks, and three pats make up', () {
    final events = <BuddyEvent>[];
    final brain = BuddyBrain(math.Random(7))
      ..resize(const Size(390, 700))
      ..onEvent = events.add
      ..grab()
      ..drag(const Offset(150, -300))
      ..release(const Offset(2400, 0));
    while (brain.mood != BuddyMood.sulk) {
      brain.tick(1 / 60);
      expect(brain.feet.dx, inInclusiveRange(40, 350));
      expect(brain.feet.dy, inInclusiveRange(96, 700));
    }
    expect(events.first, BuddyEvent.hit);
    expect(events.last, BuddyEvent.sulk);
    events.clear();
    brain
      ..pet()
      ..pet()
      ..pet();
    expect(events, [BuddyEvent.petted, BuddyEvent.petted, BuddyEvent.forgiven]);
    expect(brain.mood, BuddyMood.cheer);
  });

  test('shaking makes it dizzy, a gentle move does not', () {
    BuddyMood after(void Function(BuddyBrain) move) {
      final brain = BuddyBrain(math.Random(7))
        ..resize(const Size(390, 700))
        ..grab()
        ..drag(const Offset(140, -200));
      move(brain);
      brain.release(Offset.zero);
      while (brain.mood == BuddyMood.fly) {
        brain.tick(1 / 60);
      }
      return brain.mood;
    }

    expect(after((_) {}), BuddyMood.idle);
    expect(after((brain) {
      for (var i = 0; i < 16; i++) {
        brain.drag(Offset(i.isEven ? 30 : -30, 0));
      }
    }), BuddyMood.dizzy);
  });

  test('remembers its reader, and forgets them when the account changes',
      () async {
    SharedPreferences.setMockInitialValues({});
    int? user = 1;
    final asked = <Set<int>>[];
    BuddyMemory memory() => BuddyMemory(
          userId: () async => user,
          readerName: () async => user == 1 ? 'Aman Amanow' : null,
          likedBooks: () async => const [LibraryBook(id: 10, name: 'Görogly')],
          similarTo: (id, exclude) async {
            asked.add(exclude);
            return LibraryBook(id: id + asked.length, name: 'Similar');
          },
        );
    final first = memory();
    await first.refresh();
    expect(first.name, 'Aman');
    expect(first.today!.because, 'Görogly');
    expect(first.today!.book.id, 11);

    final reopened = memory();
    await reopened.refresh();
    expect(reopened.today!.book.id, 11);
    expect(asked, [
      {10}
    ]);

    user = null;
    await reopened.refresh();
    expect(reopened.name, isNull);
    expect(reopened.liked, isEmpty);
    expect(reopened.today, isNull);
  });

  test('gets worse without reading, and one step better per goal met', () {
    final care = BuddyCare()..startOn(0);
    expect([for (var day = 0; day <= 6; day++) care.neglectOn(day)],
        [0, 0, 1, 2, 2, 3, 3]);

    care.goalMet(6);
    expect(care.neglectOn(6), 2);
    care.goalMet(6); // the same day counts once
    expect(care.neglectOn(7), 2);
    care.goalMet(7);
    expect(care.neglectOn(7), 1);
    care.goalMet(8);
    expect(care.neglectOn(8), 0);
    care.goalMet(3); // late news about an earlier day
    expect(care.neglectOn(9), 0);
    expect(care.neglectOn(13), 3);
  });

  test('misses the reader on the fourth evening, across a year end', () {
    expect(buddyReminderTime(DateTime(2026, 12, 30, 23, 50)),
        DateTime(2027, 1, 3, 19));
  });

  test('its care survives a restart but not another account', () async {
    int? user = 1;
    SharedPreferences.setMockInitialValues(
        {'buddy_care_v1': '{"user":1,"day":0,"base":0,"best":14}'});
    DailyReadingGoalService.instance.resetForTest();
    addTearDown(DailyReadingGoalService.instance.resetForTest);
    final care = BuddyCare(userId: () async => user);
    await care.refresh();
    expect(care.neglect, 3);
    expect(care.outfits, 2);

    await DailyReadingGoalService.instance.record(15 * 60);
    expect(care.neglect, 2);
    final reopened = BuddyCare(userId: () async => user);
    await reopened.refresh();
    expect(reopened.neglect, 2);

    user = 2;
    await reopened.refresh();
    expect(reopened.neglect, 0);
    expect(reopened.outfits, 0);
  });

  testWidgets('talks when tapped, leaves the page usable, can be hidden',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    var pageTaps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Stack(fit: StackFit.expand, children: [
        GestureDetector(
            behavior: HitTestBehavior.opaque, onTap: () => pageTaps++),
        const AppBuddy(bottomInset: 100),
      ]),
    ));
    await tester.pump(const Duration(milliseconds: 50));

    final body = find.descendant(
        of: find.byType(AppBuddy), matching: find.byType(CustomPaint));
    await tester.tap(body);
    await tester.pump(const Duration(milliseconds: 50));
    expect(pageTaps, 0);
    expect(
        find.byWidgetPredicate(
            (w) => w is Text && BuddyStrings.lines().contains(w.data)),
        findsOneWidget);

    await tester.tapAt(const Offset(400, 100));
    expect(pageTaps, 1);

    await setBuddyEnabled(false);
    await tester.pump();
    expect(body, findsNothing);
    await setBuddyEnabled(true);
  });

  testWidgets('every buddy is drawn in every mood', (tester) async {
    final time = ValueNotifier<double>(1);
    for (final kind in BuddyKind.values) {
      for (final mood in BuddyMood.values) {
        await tester.pumpWidget(Center(
            child: CustomPaint(
                size: AppBuddy.size,
                painter: BuddyPainter(
                    kind,
                    BuddyBrain()
                      ..mood = mood
                      ..neglect = 3
                      ..outfits = BuddyOutfit.values.length,
                    time))));
        expect(tester.takeException(), isNull, reason: '$kind $mood');
      }
    }
  });

  testWidgets('the picked buddy is remembered and brought back into view',
      (tester) async {
    SharedPreferences.setMockInitialValues({'buddy_enabled': false});
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadBuddy();
    expect(buddyEnabled.value, isFalse);

    await tester.pumpWidget(const MaterialApp(home: BuddyScreen()));
    await tester.tap(find.text(BuddyStrings.name(BuddyKind.owl)).last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(buddyKind.value, BuddyKind.owl);
    expect(await AppPrefs.getBuddyKind(), 'owl');
    expect(await AppPrefs.isBuddyEnabled(), isTrue);
  });

  testWidgets('the choice is offered once, and can be declined',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    buddyEnabled.value = true;
    late BuildContext page;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      page = context;
      return const SizedBox();
    })));

    maybeShowBuddyPicker(page);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BuddyPicker), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(BuddyStrings.promptNoThanks));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BuddyPicker), findsNothing);
    expect(await AppPrefs.isBuddyEnabled(), isFalse);

    maybeShowBuddyPicker(page);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BuddyPicker), findsNothing);
  });

  testWidgets('can be dragged and thrown on the page', (tester) async {
    SharedPreferences.setMockInitialValues({});
    buddyEnabled.value = true;
    await tester.pumpWidget(const MaterialApp(
        home: Stack(
            fit: StackFit.expand, children: [AppBuddy(bottomInset: 100)])));
    await tester.pump(const Duration(milliseconds: 50));
    final body = find
        .descendant(
            of: find.byType(AppBuddy), matching: find.byType(CustomPaint))
        .first;
    final before = tester.getCenter(body);
    final gesture = await tester.startGesture(before);
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(20, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.getCenter(body).dy, lessThan(before.dy - 100));
    await gesture.up();
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.getCenter(body).dy, moreOrLessEquals(before.dy, epsilon: 60));
    expect(tester.takeException(), isNull);
  });
}
