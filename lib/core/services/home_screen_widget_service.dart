import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';

/// Mirrors the compact reading state that the native iOS and Android home
/// screen widgets need. Native widgets cannot read Flutter's preferences
/// directly, so every update is written through HomeWidget's shared store.
class HomeScreenWidgetService {
  HomeScreenWidgetService._();

  static const iosAppGroupId = 'group.com.aykitap.aykitap';
  static const _androidBookProvider = 'AykitapReadingWidgetProvider';
  static const _androidStreakProvider = 'AykitapStreakWidgetProvider';
  static const _iosBookKind = 'AykitapLastBookWidget';
  static const _iosStreakKind = 'AykitapStreakWidget';

  static Future<void> sync({
    required int? bookId,
    required String? title,
    String? author,
    required int page,
    required int? pageCount,
    required int streak,
    required int bestStreak,
    required int todayPages,
    required int goalMinutes,
    required List<bool> weekRead,
    String? coverUrl,
  }) async {
    try {
      await _prepare();
      await Future.wait([
        _saveBookData(
          bookId: bookId,
          title: title,
          author: author,
          page: page,
          pageCount: pageCount,
        ),
        _saveStreakData(
          streak: streak,
          bestStreak: bestStreak,
          todayPages: todayPages,
          goalMinutes: goalMinutes,
          weekRead: weekRead,
        ),
      ]);
      await Future.wait([_updateBookWidget(), _updateStreakWidget()]);
      await _saveCoverAndRefresh(coverUrl, updateCover: true);
    } catch (error, stackTrace) {
      debugPrint('Home-screen widget sync failed: $error\n$stackTrace');
    }
  }

  static Future<void> syncBook({
    required int? bookId,
    required String? title,
    String? author,
    required int page,
    required int? pageCount,
    String? coverUrl,
    bool updateCover = false,
  }) async {
    try {
      await _prepare();
      await _saveBookData(
        bookId: bookId,
        title: title,
        author: author,
        page: page,
        pageCount: pageCount,
      );
      // Text and progress appear immediately. A remote cover can arrive in a
      // second lightweight refresh without holding the rest of the widget.
      await _updateBookWidget();
      await _saveCoverAndRefresh(coverUrl, updateCover: updateCover);
    } catch (error, stackTrace) {
      debugPrint('Home-screen book widget sync failed: $error\n$stackTrace');
    }
  }

  static Future<void> syncStreak({
    required int streak,
    required int bestStreak,
    required int todayPages,
    required int goalMinutes,
    required List<bool> weekRead,
  }) async {
    try {
      await _prepare();
      await _saveStreakData(
        streak: streak,
        bestStreak: bestStreak,
        todayPages: todayPages,
        goalMinutes: goalMinutes,
        weekRead: weekRead,
      );
      await _updateStreakWidget();
    } catch (error, stackTrace) {
      debugPrint('Home-screen streak widget sync failed: $error\n$stackTrace');
    }
  }

  static Future<void> _prepare() => HomeWidget.setAppGroupId(iosAppGroupId);

  static Future<void> _saveBookData({
    required int? bookId,
    required String? title,
    required String? author,
    required int page,
    required int? pageCount,
  }) async {
    // home_widget 0.9.3 forwards Dart null as NSNull to iOS UserDefaults,
    // which raises a native exception that Dart's try/catch cannot catch.
    // Use the same empty-state defaults as the native widget readers.
    await Future.wait([
      HomeWidget.saveWidgetData<int>('book_id', bookId ?? -1),
      HomeWidget.saveWidgetData<String>(
        'book_title',
        title ?? 'Start your reading journey',
      ),
      HomeWidget.saveWidgetData<String>('book_author', author ?? ''),
      HomeWidget.saveWidgetData<int>('book_page', page),
      HomeWidget.saveWidgetData<int>('book_page_count', pageCount ?? 0),
    ]);
  }

  static Future<void> _saveStreakData({
    required int streak,
    required int bestStreak,
    required int todayPages,
    required int goalMinutes,
    required List<bool> weekRead,
  }) async {
    final now = DateTime.now();
    await Future.wait([
      HomeWidget.saveWidgetData<int>('streak', streak),
      HomeWidget.saveWidgetData<int>('best_streak', bestStreak),
      HomeWidget.saveWidgetData<int>('today_pages', todayPages),
      HomeWidget.saveWidgetData<int>('today_weekday', now.weekday),
      // Lets the native side notice that midnight (or Monday) has passed
      // since these numbers were written, without the app being opened.
      HomeWidget.saveWidgetData<String>(
          'streak_date',
          '${now.year}-${now.month.toString().padLeft(2, '0')}-'
              '${now.day.toString().padLeft(2, '0')}'),
      HomeWidget.saveWidgetData<int>('goal_minutes', goalMinutes),
      HomeWidget.saveWidgetData<String>(
        'week_read',
        weekRead.map((met) => met ? '1' : '0').join(),
      ),
    ]);
  }

  static Future<void> _saveCoverAndRefresh(
    String? coverUrl, {
    required bool updateCover,
  }) async {
    if (!updateCover) return;
    if (coverUrl == null || coverUrl.isEmpty) {
      // An empty path shows the native placeholder without sending NSNull.
      await HomeWidget.saveWidgetData<String>('book_cover', '');
      await HomeWidget.saveWidgetData<String>('book_cover_url', '');
      await _updateBookWidget();
      return;
    }
    final savedUrl = await HomeWidget.getWidgetData<String>('book_cover_url');
    if (savedUrl == coverUrl) {
      final path = await HomeWidget.getWidgetData<String>('book_cover');
      if (path != null && path.isNotEmpty && File(path).existsSync()) return;
    } else {
      // Until the new cover arrives (or if it never does, offline), the
      // placeholder is right and the previous book's cover is wrong.
      await HomeWidget.saveWidgetData<String>('book_cover', '');
      await _updateBookWidget();
    }
    try {
      await HomeWidget.saveImage(
        'book_cover',
        // Full-size covers exceed what iOS lets a widget draw, and the whole
        // widget then goes blank.
        ResizeImage(NetworkImage(coverUrl), width: 360),
        appGroupId: iosAppGroupId,
      );
      await HomeWidget.saveWidgetData<String>('book_cover_url', coverUrl);
      await _updateBookWidget();
    } catch (error) {
      // A cover failure must never prevent title/page/streak data appearing.
      debugPrint('Home-screen widget cover could not be cached: $error');
    }
  }

  // iOS throttles reload requests from an app that is on screen, so each sync
  // refreshes only the widget whose data it wrote.
  static Future<void> _updateBookWidget() => HomeWidget.updateWidget(
        androidName: _androidBookProvider,
        iOSName: _iosBookKind,
        qualifiedAndroidName: 'com.aykitap.aykitap.$_androidBookProvider',
      );

  static Future<void> _updateStreakWidget() => HomeWidget.updateWidget(
        androidName: _androidStreakProvider,
        iOSName: _iosStreakKind,
        qualifiedAndroidName: 'com.aykitap.aykitap.$_androidStreakProvider',
      );
}
