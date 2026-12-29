import 'dart:convert';
import 'package:aykitap/core/localization/localization_delegates.dart';
import 'package:aykitap/core/localization/strings/profile_feedback_strings.dart';
import 'package:aykitap/core/localization/strings/support_strings.dart';
import 'package:aykitap/core/network/dio_client.dart';
import 'package:aykitap/core/services/support_service.dart';
import 'package:aykitap/core/theme/app_material_theme.dart';
import 'package:aykitap/modules/support/support_conversation_screen.dart';
import 'package:aykitap/modules/support/support_screen.dart';
import 'package:dio/dio.dart';
// Both Material widget families coexist in the application.
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart' as legacy;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import '../../support/fake_dio_adapter.dart';

class _Backend extends FakeDioAdapter {
  String status = 'closed';
  int unread = 1;
  int detailRequests = 0;
  final messages = <Map<String, dynamic>>[
    {
      'id': 31,
      'sender': 'admin',
      'body': 'A reply',
      'created_at': '2026-12-05T10:21:00Z'
    },
  ];
  Map<String, dynamic> get thread => {
        'id': 12,
        'status': status,
        'created_at': '2026-12-04T08:10:00Z',
        'messages': messages
      };
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    requests.add(options);
    Object data = thread;
    if (options.path.endsWith('unread-count')) {
      data = {'unread_count': unread};
    } else if (options.path == '/problems/my') {
      data = {
        'items': [
          {...thread, 'last_message': messages.last, 'unread_count': unread}
        ],
        'unread_count': unread
      };
    } else if (options.path.endsWith('/messages')) {
      status = 'open';
      messages.add({
        'id': 32,
        'sender': 'user',
        'body': (options.data as Map)['body'],
        'created_at': '2026-12-05T10:22:00Z'
      });
      data = thread;
    } else if (options.path == '/problems/my/12') {
      detailRequests++;
      unread = 0;
      data = thread;
    }
    return ResponseBody.fromString(jsonEncode({'data': data}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }
}

Future<void> _drain(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget app(Widget screen) => MaterialApp(
    localizationsDelegates: kAppLocalizationsDelegates,
    supportedLocales: kAppSupportedLocales,
    builder: (_, child) => AppMaterialTheme(isDark: true, child: child!),
    home: screen);
void main() {
  late _Backend backend;
  void prepare() {
    FakeDioAdapter.install();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => switch ((call.arguments as Map?)?['key']) {
                  'bearer_token' => 'test-token',
                  'auth_user_id' => '7',
                  _ => null,
                });
    SupportService.instance.clear();
    backend = _Backend();
    DioClient.instance.httpClientAdapter = backend;
  }

  testWidgets(
      'closed conversation still allows a message and then shows reopened state',
      (tester) async {
    prepare();
    await tester
        .pumpWidget(app(const SupportConversationScreen(problemId: 12)));
    await _drain(tester);
    expect(find.text(SupportStrings.status('closed')), findsOneWidget);
    expect(find.text('A reply'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' follow up ');
    await tester.pump();
    await tester.tap(find.byTooltip(SupportStrings.send));
    await _drain(tester);
    expect(find.text(SupportStrings.status('open')), findsOneWidget);
    expect(find.text('follow up'), findsOneWidget);
    expect(SupportService.instance.unreadCount, 0);
    final posted =
        backend.requests.singleWhere((r) => r.path.endsWith('/messages'));
    expect(posted.data, {'body': 'follow up'});
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'foreground reply reloads the open conversation and clears unread after reading',
      (tester) async {
    prepare();
    await tester
        .pumpWidget(app(const SupportConversationScreen(problemId: 12)));
    await _drain(tester);
    backend.messages.add({
      'id': 33,
      'sender': 'admin',
      'body': 'Second reply',
      'created_at': '2026-12-05T10:23:00Z'
    });
    backend.unread = 1;
    SupportService.instance.receivedReply(12);
    await _drain(tester);
    expect(find.text('Second reply'), findsOneWidget);
    expect(SupportService.instance.unreadCount, 0);
    await tester.pumpWidget(const SizedBox());
    final requests = backend.detailRequests;
    SupportService.instance.receivedReply(12);
    await _drain(tester);
    expect(backend.detailRequests, requests);
  });
  testWidgets(
      'new problem form accepts one trimmed character and opens the returned conversation',
      (tester) async {
    prepare();
    await tester.pumpWidget(app(const SupportScreen()));
    await _drain(tester);
    await tester.tap(find.byTooltip(SupportStrings.newProblem));
    await _drain(tester);
    await tester.enterText(find.byType(legacy.TextField), ' x ');
    await tester.pump();
    await tester.tap(find.text(ProfileFeedbackStrings.send));
    await _drain(tester);
    expect(find.byType(SupportConversationScreen), findsOneWidget);
    final created = backend.requests
        .singleWhere((r) => r.path == '/problems' && r.method == 'POST');
    expect(created.data, {'problem': 'x'});
    expect(backend.detailRequests, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });
}
