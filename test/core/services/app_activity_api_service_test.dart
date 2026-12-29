import 'package:aykitap/core/services/app_activity_api_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_dio_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reports whether the phone is an iPhone or an Android', () async {
    final adapter = FakeDioAdapter.install();
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(await AppActivityApiService.report(seconds: 60),
          AppActivityDelivery.delivered);
    }
    expect([
      for (final r in adapter.requests) r.data
    ], [
      {'seconds': 60, 'platform': 'ios'},
      {'seconds': 60, 'platform': 'android'},
    ]);
  });
}
