import 'dart:typed_data';

import 'package:aykitap/core/services/app_update_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers like Apple does: JSON labelled `text/javascript`, and nothing at
/// all from storefronts the app is not sold in.
class _AppStore implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final sold = options.queryParameters['country'] == 'tr';
    return ResponseBody.fromString(
      sold
          ? '\n\n{"resultCount":1,"results":[{"version":"2.0.4","trackId":7,'
              '"trackViewUrl":"https://apps.apple.com/tr/app/id7"}]}'
          : '\n\n{"resultCount":0,"results":[]}',
      200,
      headers: {
        Headers.contentTypeHeader: ['text/javascript; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('reads the App Store version from a text/javascript answer', () async {
    final real = AppUpdateService.dio.httpClientAdapter;
    AppUpdateService.dio.httpClientAdapter = _AppStore();
    addTearDown(() => AppUpdateService.dio.httpClientAdapter = real);

    final release = await AppUpdateService.instance.appStoreRelease('x');
    expect(release?.$1, '2.0.4');
    expect(release?.$2, Uri.parse('https://apps.apple.com/tr/app/id7'));
  });

  test('compares versions by number', () {
    expect(isNewerVersion('2.0.10', '2.0.9'), isTrue);
    expect(isNewerVersion('2.0.4', '2.0.4'), isFalse);
    expect(isNewerVersion('2.0.3', '2.0.4'), isFalse);
  });
}
