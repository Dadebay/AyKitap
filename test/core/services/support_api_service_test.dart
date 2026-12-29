import 'dart:convert';

import 'package:aykitap/core/localization/strings/api_error_strings.dart';
import 'package:aykitap/core/models/support_conversation.dart';
import 'package:aykitap/core/network/dio_client.dart';
import 'package:aykitap/core/services/auth_api_service.dart';
import 'package:aykitap/core/services/deep_link_service.dart';
import 'package:aykitap/core/services/firebase_messaging_service.dart';
import 'package:aykitap/core/services/support_api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_dio_adapter.dart';

Map<String, dynamic> conversation({String status = 'closed'}) => {
      'id': 12,
      'status': status,
      'created_at': '2026-12-04T08:10:00Z',
      'messages': [
        {
          'id': 31,
          'sender': 'admin',
          'body': 'A reply',
          'created_at': '2026-12-05T10:21:00Z'
        }
      ],
    };

class _Adapter extends FakeDioAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    requests.add(options);
    Object data =
        conversation(status: options.method == 'POST' ? 'open' : 'closed');
    if (options.path == SupportApiService.conversations) {
      data = {
        'items': [
          {...conversation(), 'last_message_at': '2026-12-05T10:00:00Z'},
          {
            ...conversation(),
            'id': 13,
            'last_message_at': '2026-12-05T11:00:00Z',
            'unread_count': 2
          },
        ],
        'unread_count': 2
      };
    }
    if (options.path.endsWith('unread-count')) data = {'unread_count': 2};
    return ResponseBody.fromString(jsonEncode({'data': data}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Adapter adapter;
  setUp(() {
    FakeDioAdapter.install();
    adapter = _Adapter();
    DioClient.instance.httpClientAdapter = adapter;
  });
  test('support text is trimmed and constrained to 1–5000 characters',
      () async {
    expect(await SupportApiService.create(' x '), 12);
    expect((adapter.requests.last.data as Map)['problem'], 'x');
    expect(SupportApiService.validatedText('a' * 5000), hasLength(5000));
    expect(() => SupportApiService.validatedText('   '), throwsFormatException);
    expect(() => SupportApiService.validatedText('a' * 5001),
        throwsFormatException);
  });
  test(
      'list is newest first, detail uses read-marking endpoint, closed conversation can be reopened',
      () async {
    final items = await SupportApiService.list();
    expect(items.map((e) => e.id), [13, 12]);
    expect(items.first.unreadCount, 2);
    expect((await SupportApiService.get(12)).status, 'closed');
    expect(adapter.requests.last.path, '/problems/my/12');
    final updated = await SupportApiService.send(12, ' follow up ');
    expect(updated.status, 'open');
    expect(adapter.requests.last.path, '/problems/my/12/messages');
    expect((adapter.requests.last.data as Map)['body'], 'follow up');
  });
  test(
      'support timestamps preserve the instant and are displayed in local time',
      () {
    final message =
        SupportConversation.fromJson(conversation()).messages.single;
    expect(message.createdAt.isUtc, isFalse);
    expect(message.createdAt.toUtc(), DateTime.parse('2026-12-05T10:21:00Z'));
    expect(message.isUser, isFalse);
  });
  test(
      'support push routing accepts string IDs and ignores invalid IDs/other notification types',
      () {
    expect(
        deepLinkUriFromNotificationData(
            {'type': 'problem_reply', 'problem_id': '12'}),
        Uri.parse('aykitap://support/12'));
    expect(
        deepLinkUriFromNotificationData(
            {'type': 'problem_reply', 'problem_id': '-1'}),
        isNull);
    expect(
        deepLinkUriFromNotificationData(
            {'type': 'problem_reply', 'problem_id': 'bad'}),
        isNull);
    expect(
        deepLinkUriFromNotificationData({'type': 'other', 'problem_id': '12'}),
        isNull);
  });
  test(
      'FCM unregister uses the still-authenticated session and sends explicit null',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => (call.arguments as Map?)?['key'] == 'bearer_token'
                ? 'test-token'
                : null);
    await FirebaseMessagingService.instance.unregisterFromBackend();
    final request = adapter.requests.single;
    expect(request.method, 'PATCH');
    expect(request.path, '/users/fcm-token');
    expect(request.data, {'fcm_token': null});
    expect(request.headers['Authorization'], 'Bearer test-token');
    await AuthApiService.updateFcmToken(fcmToken: 'new-token');
    expect(adapter.requests.last.data, {'fcm_token': 'new-token'});
  });
  test(
      'only explicit account bans trigger global sign-out, subscription 403 does not',
      () {
    DioException error(String message, {int code = 403}) => DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: Response(
            requestOptions: RequestOptions(path: '/test'),
            statusCode: code,
            data: {'message': message}));
    expect(isBannedAccountResponse(error('Account is banned')), isTrue);
    expect(isBannedAccountResponse(error('Subscription required')), isFalse);
    expect(isBannedAccountResponse(error('Account is banned', code: 400)),
        isFalse);
    expect(ApiErrorStrings.localizeServerMessage('Account is banned'),
        ApiErrorStrings.accountBanned);
  });
}
