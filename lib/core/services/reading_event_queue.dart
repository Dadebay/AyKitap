import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../models/reading_event.dart';

/// Account-scoped queue with serialized read/modify/write operations. Enqueue
/// completes only after durable preferences have been written, before HTTP.
class ReadingEventQueue {
  Future<void> _write = Future.value();
  String _key(String owner) => 'reading_events_v1_$owner';
  Future<T> _serial<T>(Future<T> Function() action) {
    final next = _write.then((_) => action());
    _write = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<List<ReadingEvent>> _read(
      SharedPreferences prefs, String owner) async {
    final raw = prefs.getString(_key(owner));
    if (raw == null) return [];
    // Do not silently erase a queue that cannot be decoded.
    return (jsonDecode(raw) as List)
        .map((e) => ReadingEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> add(String owner, ReadingEvent event) => _serial(() async {
        final prefs = await SharedPreferences.getInstance();
        final events = await _read(prefs, owner);
        if (events.any((e) => e.id == event.id)) return;
        events.add(event);
        final stored = await prefs.setString(
            _key(owner), jsonEncode(events.map((e) => e.toJson()).toList()));
        if (!stored) {
          throw StateError('Reading event queue could not be persisted');
        }
      });
  Future<List<ReadingEvent>> pending(String owner, {int limit = 500}) =>
      _serial(() async {
        final prefs = await SharedPreferences.getInstance();
        return (await _read(prefs, owner)).take(limit).toList();
      });
  Future<void> acknowledge(String owner, Set<String> ids) => _serial(() async {
        final prefs = await SharedPreferences.getInstance();
        final events = (await _read(prefs, owner))
            .where((e) => !ids.contains(e.id))
            .toList();
        if (events.isEmpty) {
          await prefs.remove(_key(owner));
        } else {
          await prefs.setString(
              _key(owner), jsonEncode(events.map((e) => e.toJson()).toList()));
        }
      });
}
