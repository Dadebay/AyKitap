import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../utils/log_redaction.dart';
import 'auth_api_service.dart';
import 'auth_session.dart';
import 'deep_link_service.dart';
import 'local_notifications_service.dart';
import 'notification_dedup_service.dart';
import 'support_service.dart';

/// Push notifications — same singleton pattern as [AnalyticsService].
/// Firebase itself is already brought up by `AnalyticsService.init()` before
/// this runs, so [init] doesn't call [Firebase.initializeApp] again; the
/// background handler runs in its own isolate though, which doesn't share
/// that state, so it guards its own init.
///
/// This is the app's **transactional** push provider: account, purchase,
/// security and anything else the backend sends directly, plus the
/// `/users/fcm-token` handshake that makes those deliverable. Engagement
/// campaigns (continue-reading, streak, Shipaton) belong to [OneSignalService]
/// instead — see its doc comment for the full split.
///
/// The two providers share one Firebase project, so OneSignal's campaigns
/// also arrive on this class's [FirebaseMessaging.onMessage] stream. They are
/// filtered out in [_onForegroundMessage]; see [oneSignalNotificationId].
class FirebaseMessagingService {
  FirebaseMessagingService._();
  static final FirebaseMessagingService instance = FirebaseMessagingService._();

  /// Brings the messaging stack up **without** asking for permission.
  ///
  /// The native prompt used to fire from here, at boot, before the user had
  /// seen anything explaining it. It is now raised once from the app shell
  /// (see `NotificationPermissionFlow`) and only ever through OneSignal, so
  /// the two SDKs can't each raise a prompt of their own.
  Future<void> init() async {
    await LocalNotificationsService.instance.init();
    // Firebase deliberately suppresses notification banners while an iOS app
    // is open unless these presentation options are set. This is independent
    // of the user's notification permission.
    if (Platform.isIOS) {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }
    // On iOS, APNs registration is initiated by the permission request. Get
    // the FCM token only afterwards, so it is correctly associated with the
    // APNs token before it is used by Firebase Console or our backend.
    await _printTokens();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_onMessageOpenedApp);
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) _onMessageOpenedApp(initialMessage);

    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      _debugPrintColored(
          'FCM token refreshed: ${maskSecret(token)}', _AnsiColor.cyan);
      unawaited(_syncTokenWithBackend(token));
    });
  }

  /// Re-sends whatever FCM token this device currently holds. Boot-time
  /// [_printTokens] fires before a fresh login exists in [AuthSession], so
  /// its own sync attempt is a no-op then — callers like [OtpVerifyScreen]
  /// call this right after a successful login to close that gap without
  /// waiting for the next [onTokenRefresh] event (which can be days later).
  Future<void> syncCurrentTokenIfLoggedIn({bool force = true}) async {
    _allowTokenRegistration = true;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _syncTokenWithBackend(token, force: force);
    } catch (e) {
      _debugPrintColored('FCM token fetch failed: $e', _AnsiColor.red);
    }
  }

  /// Never throws — a push-token sync failure must not surface anywhere
  /// near login or app boot, both of which call this in fire-and-forget style.
  ///
  /// [init]'s `onTokenRefresh` listener, [syncCurrentTokenIfLoggedIn], and
  /// boot-time [_printTokens] all funnel through here and mostly report the
  /// same still-current token — PATCHing every time would be a request per
  /// app launch for nothing, so this skips the call when [token] matches
  /// the last one that actually made it to the backend.
  bool _allowTokenRegistration = true;
  Future<void> _tokenWrites = Future.value();
  Future<void> _syncTokenWithBackend(String token, {bool force = false}) {
    return _tokenWrites = _tokenWrites.catchError((_) {}).then((_) async {
      if (!_allowTokenRegistration || !await AuthSession.isLoggedIn()) return;
      if (!force && await AuthSession.getLastSyncedFcmToken() == token) return;
      final owner = await AuthSession.getUserId();
      try {
        await AuthApiService.updateFcmToken(fcmToken: token);
        if (owner == await AuthSession.getUserId()) {
          await AuthSession.saveLastSyncedFcmToken(token);
        }
      } catch (e) {
        _debugPrintColored('FCM token sync failed: $e', _AnsiColor.red);
      }
    });
  }

  /// Must run before logout invalidates the bearer token. Serialize behind
  /// registrations so an older pending sync cannot reattach it afterwards.
  Future<void> unregisterFromBackend() {
    _allowTokenRegistration = false;
    return _tokenWrites = _tokenWrites.catchError((_) {}).then((_) async {
      if (!await AuthSession.isLoggedIn()) return;
      try {
        await AuthApiService.updateFcmToken(fcmToken: null);
      } catch (e) {
        _debugPrintColored('FCM unregister failed: $e', _AnsiColor.red);
      }
    });
  }

  Future<void> _printTokens() async {
    try {
      final fcmToken = await FirebaseMessaging.instance.getToken();
      _debugPrintColored(
          'FCM token: ${fcmToken == null ? 'null' : maskSecret(fcmToken)}',
          _AnsiColor.cyan);
      if (fcmToken != null)
        unawaited(_syncTokenWithBackend(fcmToken, force: true));
    } catch (e) {
      _debugPrintColored('FCM token fetch failed: $e', _AnsiColor.red);
    }

    try {
      // iOS only — null on Android, and on iOS until the APNs handshake
      // completes (can take a beat right after a fresh install).
      final apnsToken = await FirebaseMessaging.instance.getAPNSToken();
      _debugPrintColored(
          'APNS token: ${apnsToken == null ? 'null' : maskSecret(apnsToken)}',
          _AnsiColor.magenta);
    } catch (e) {
      _debugPrintColored('APNS token fetch failed: $e', _AnsiColor.red);
    }
  }

  /// The OneSignal notification id carried by [data], or null when this
  /// payload didn't come from OneSignal.
  ///
  /// Every OneSignal notification carries a `custom` field holding a JSON
  /// object with an `i` key — the OneSignal notification id. Their own
  /// documentation calls that key required: without it their SDKs won't
  /// process the notification, fire click events, or record analytics. So
  /// this is a structural property of their payload, not a guess about its
  /// text — no substring sniffing, which would break the moment a campaign's
  /// wording changed.
  ///
  /// FCM flattens every data value to a string in transit, hence the decode;
  /// an already-decoded map is accepted too so the check doesn't depend on
  /// which layer handed the payload over.
  @visibleForTesting
  static String? oneSignalNotificationId(Map<String, dynamic> data) {
    final raw = data['custom'];
    Object? decoded = raw;
    if (raw is String) {
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        return null;
      }
    }
    if (decoded is! Map) return null;
    final id = decoded['i'];
    return (id is String && id.isNotEmpty) ? id : null;
  }

  void _onForegroundMessage(RemoteMessage message) {
    // OneSignal delivers through this same Firebase project, so its
    // engagement campaigns land on this stream as well — and the OneSignal
    // SDK already presents them itself. Re-showing one here is exactly the
    // double banner the two-provider setup has to avoid.
    if (oneSignalNotificationId(message.data) != null) return;

    if (message.data['type'] == 'problem_reply') {
      final id = int.tryParse('${message.data['problem_id']}');
      if (id != null && id > 0) SupportService.instance.receivedReply(id);
    }
    final notification = message.notification;
    // iOS now presents the remote message itself (configured in [init]). A
    // second local notification here would create duplicate banners.
    if (notification == null || Platform.isIOS) return;

    // FCM can redeliver a message id (a retry, or a reconnect replaying the
    // queue). One banner per message, whatever the transport does.
    final messageId = message.messageId;
    if (messageId != null &&
        !NotificationDedupService.instance.claim('fcm-show:$messageId')) {
      return;
    }
    LocalNotificationsService.instance.showNotification(
      notification.title,
      notification.body,
      jsonEncode(message.data),
    );
  }

  void _onMessageOpenedApp(RemoteMessage message) {
    debugPrint('Notification opened app: ${redactedForLog(message.data)}');
    unawaited(DeepLinkService.instance.handleNotificationData(message.data));
  }
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  }
}

/// ANSI colour codes — most terminals `flutter run` prints into (including
/// VS Code's and Android Studio's) render these, so the token lines jump
/// out instead of blending into the wall of platform log noise around them.
enum _AnsiColor {
  cyan('\x1B[36m'),
  magenta('\x1B[35m'),
  red('\x1B[31m');

  final String code;
  const _AnsiColor(this.code);
}

const _ansiReset = '\x1B[0m';

void _debugPrintColored(String message, _AnsiColor color) {
  debugPrint('${color.code}$message$_ansiReset');
}
