import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../modules/auth/phone_login_screen.dart';
import '../localization/strings/api_error_strings.dart';
import '../navigation/root_navigator.dart';
import '../widgets/app_snackbar.dart';
import 'account_service.dart';
import 'auth_session.dart';
import 'book_access_service.dart';
import 'analytics_service.dart';
import 'onesignal_service.dart';
import 'purchase_mode_service.dart';
import 'streak_service.dart';
import 'subscription_service.dart';
import 'support_service.dart';

/// Reacts to a 401 from any authenticated request ([DioClient]'s `onError`)
/// as the backend having logged this device out from under it — same
/// symptom either way: `GET /users/me`, `GET /books/all?my_books=true`, ...
/// every authenticated call after the token died fails the same way, so
/// whatever screen is open just keeps erroring instead of telling the user
/// what happened.
///
/// Clears the same local session state the "Çykmak" button does
/// ([SettingsScreen]'s `_confirmLogout`), then pushes the login screen so
/// there's a way back in instead of a dead end.
class SessionExpiryHandler {
  SessionExpiryHandler._();
  static final instance = SessionExpiryHandler._();

  // A single revoked token fails every request already in flight at that
  // moment, each landing here within moments of the others — without this,
  // each one would push its own login screen on top of the last.
  bool _handling = false;

  /// [path] and [host] name the request whose 401 caused this. Logged
  /// because a forced re-login is the most disruptive thing the app does to
  /// a signed-in reader, and until now it left no trace of *which* call
  /// decided the session was over — a genuinely expired token and a single
  /// endpoint answering 401 for its own unrelated reason look identical from
  /// the outside. [host] is included because the client fails over to a
  /// second base URL on a connection error (see [DioClient]): a token the
  /// primary host issued being rejected by the fallback would show up here
  /// as a 401 from the other host.
  Future<void> handleBanned() => _handle(banned: true);

  Future<void> handleUnauthorized({String? path, String? host}) =>
      _handle(path: path, host: host);

  Future<void> _handle(
      {String? path, String? host, bool banned = false}) async {
    if (kDebugMode) {
      debugPrint('\x1B[31m\x1B[1m🚪 SESSION 401 — signing out because '
          '"${path ?? "?"}" on "${host ?? "?"}" returned 401\x1B[0m');
    }
    if (_handling) return;
    // Only a session that *was* believed valid counts — a request that
    // simply went out with no token yet (a cold-start race, a deliberately
    // anonymous call) isn't "your session expired", it's just unauthenticated.
    _handling = true;
    try {
      final hadSession = await AuthSession.getToken() != null;
      if (!hadSession) {
        final context = rootNavigatorKey.currentState?.overlay?.context;
        if (banned && context != null && context.mounted) {
          context.showAppSnackBar(ApiErrorStrings.accountBanned, isError: true);
        }
        return;
      }
      SupportService.instance.clear();
      StreakService.instance.clearForSignedOutUser();
      await AuthSession.clearToken();
      // Same cache-drop order as a manual logout: the cached /users/me
      // record and this account's purchased/subscription state, so nothing
      // of this session leaks into whoever logs in next on this device.
      AccountService.instance.clear();
      await BookAccessService.instance.clear();
      await SubscriptionService.instance.clear();
      // ...and the engagement provider's identity and tags, so campaigns
      // segmented on this account stop reaching the device.
      await OneSignalService.instance.logout();
      await AnalyticsService.instance.setUser(null);
      // The config belongs to the signed-out account. A 401 refresh would
      // leave its previous Android purchase mode cached.
      PurchaseModeService.instance.clearForSignedOutUser();
      final navigator = rootNavigatorKey.currentState;
      if (navigator == null) return;
      if (banned) {
        final context = navigator.overlay?.context;
        if (context != null && context.mounted) {
          await showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                      content: Text(ApiErrorStrings.accountBanned),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(MaterialLocalizations.of(context)
                                .okButtonLabel))
                      ]));
        }
      }
      final route =
          MaterialPageRoute<void>(builder: (_) => const PhoneLoginScreen());
      if (banned) {
        await navigator.pushAndRemoveUntil(route, (_) => false);
      } else {
        await navigator.push(route);
      }
    } finally {
      _handling = false;
    }
  }
}
