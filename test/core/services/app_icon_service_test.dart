import 'package:aykitap/core/services/app_icon_service.dart';
import 'package:aykitap/core/widgets/snowfall.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.aykitap.aykitap/app_icon');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('the launcher icon follows the same season as the in-app logo',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    await syncAppIcon();
    expect(calls.single.method, 'setNewYear');
    expect(calls.single.arguments, kNewYearTheme);
  });

  test('a refused change never reaches the app', () async {
    messenger.setMockMethodCallHandler(
        channel, (_) async => throw PlatformException(code: 'icon'));
    await syncAppIcon();
    messenger.setMockMethodCallHandler(channel, null);
    await syncAppIcon();
  });
}
