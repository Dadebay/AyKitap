import 'dart:convert';
import 'package:aykitap/core/models/reading_event.dart';
import 'package:aykitap/core/services/reading_event_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ReadingEvent event({int? bookId}) => ReadingEvent.create(
    startedAt: DateTime.parse('2026-12-04T18:40:00Z'),
    endedAt: DateTime.parse('2026-12-04T18:55:00Z'),
    seconds: 900,
    pages: 16,
    bookId: bookId);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('event UUID and complete payload survive process restart unchanged',
      () async {
    final first = event(bookId: 123);
    expect(
        first.id,
        matches(RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    await ReadingEventQueue().add('user1', first);
    final prefs = await SharedPreferences.getInstance();
    final saved =
        (jsonDecode(prefs.getString('reading_events_v1_user1')!) as List)
            .single;
    expect(saved, first.toJson());
    expect((await ReadingEventQueue().pending('user1')).single.toJson(),
        first.toJson());
  });
  test('local book keys are never sent as catalogue book IDs', () {
    expect(event().toJson().containsKey('book_id'), isFalse);
    expect(event(bookId: -17).toJson().containsKey('book_id'), isFalse);
    expect(event(bookId: 123).toJson()['book_id'], 123);
  });
  test('concurrent enqueue/ack preserve new events and isolate accounts',
      () async {
    final queue = ReadingEventQueue();
    final first = event();
    final second = event();
    await queue.add('user1', first);
    await Future.wait([
      queue.acknowledge('user1', {first.id}),
      queue.add('user1', second),
      queue.add('user2', first)
    ]);
    expect((await queue.pending('user1')).single.id, second.id);
    expect((await queue.pending('user2')).single.id, first.id);
    await queue.add('user1', second);
    expect(await queue.pending('user1'), hasLength(1));
  });
}
