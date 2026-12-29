import 'dart:async';
import 'package:flutter/foundation.dart';
import '../network/api_exception.dart';
import 'auth_session.dart';
import 'support_api_service.dart';

class SupportService extends ChangeNotifier {
  SupportService._();
  static final instance = SupportService._();
  int _unread = 0;
  int _generation = 0;
  int get unreadCount => _unread;
  Future<void>? _refresh;
  final _replies = StreamController<int>.broadcast();
  Stream<int> get replies => _replies.stream;
  Future<void> refreshUnread() =>
      _refresh ??= _loadUnread().whenComplete(() => _refresh = null);
  Future<void> _loadUnread() async {
    if (!await AuthSession.isLoggedIn()) return;
    final owner = await AuthSession.getUserId();
    final generation = _generation;
    try {
      final count = await SupportApiService.unreadCount();
      if (generation != _generation || owner != await AuthSession.getUserId()) {
        return;
      }
      _unread = count;
      notifyListeners();
    } on ApiException {/* Keep the badge on temporary connection failures. */}
  }

  Future<void> refreshAfterRead() async {
    await _refresh;
    await refreshUnread();
  }

  void receivedReply(int id) {
    _replies.add(id);
    unawaited(refreshUnread());
  }

  void clear() {
    _generation++;
    _unread = 0;
    notifyListeners();
  }
}
