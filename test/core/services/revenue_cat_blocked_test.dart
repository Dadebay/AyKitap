import 'dart:io';

import 'package:aykitap/core/services/revenue_cat_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the relay only where RevenueCat is unreachable', () async {
    Future<bool> blocked(String ip) =>
        isRevenueCatBlocked(lookup: (_) async => [InternetAddress(ip)]);
    expect(await blocked('127.0.0.1'), isTrue);
    expect(await blocked('13.226.244.38'), isFalse);
    expect(
        await isRevenueCatBlocked(
            lookup: (_) async => throw const SocketException('no dns')),
        isTrue);
  });
}
