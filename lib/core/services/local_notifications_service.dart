import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'deep_link_service.dart';

/// Displays push notifications as native local notifications while the app
/// is in the foreground — [FirebaseMessaging.onMessage] fires but, unlike
/// background/terminated pushes, doesn't show anything on its own.
class LocalNotificationsService {
  LocalNotificationsService._();
  static final LocalNotificationsService instance =
      LocalNotificationsService._();

  late final FlutterLocalNotificationsPlugin _plugin;
  final _androidChannel = const AndroidNotificationChannel(
    'channel_id',
    'Channel name',
    description: 'Push notification channel',
    importance: Importance.max,
  );

  Future<void>? _started;
  int _notificationIdCounter = 0;

  /// Out of [_notificationIdCounter]'s way.
  static const _reminderId = 1 << 20;

  Future<void> init() => _started ??= _start();

  Future<void> _start() async {
    _plugin = FlutterLocalNotificationsPlugin();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    // All three deliberately false: this plugin initialises at boot, and
    // asking here would raise the iOS permission prompt before the user has
    // seen the in-app explanation. Permission is requested once, later, and
    // only through OneSignal — see `NotificationPermissionFlow`.
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
        onDidReceiveNotificationResponse: (response) =>
            handlePayload(response.payload));
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_androidChannel);
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      handlePayload(launch?.notificationResponse?.payload);
    }
  }

  static void handlePayload(String? payload) {
    if (payload == null) return;
    try {
      final data = jsonDecode(payload);
      if (data is Map)
        unawaited(DeepLinkService.instance
            .handleNotificationData(Map<String, dynamic>.from(data)));
    } on FormatException {/* Old or external local-notification payload. */}
  }

  /// Shows [title] once at [at], even offline; replaces the previous one.
  Future<void> scheduleReminder(DateTime at, String title, String body) async {
    await init();
    await _plugin.zonedSchedule(
      _reminderId,
      title,
      body,
      tz.TZDateTime.from(at, tz.UTC),
      _details,
      // Exact alarms need a permission of their own; an hour late is fine.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancelReminder() async {
    await init();
    await _plugin.cancel(_reminderId);
  }

  Future<void> showNotification(
      String? title, String? body, String? payload) async {
    await _plugin.show(
      _notificationIdCounter++,
      title,
      body,
      _details,
      payload: payload,
    );
  }

  NotificationDetails get _details {
    final androidDetails = AndroidNotificationDetails(
      _androidChannel.id,
      _androidChannel.name,
      channelDescription: _androidChannel.description,
      importance: Importance.max,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    return NotificationDetails(android: androidDetails, iOS: iosDetails);
  }
}
