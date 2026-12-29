import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app code uses one Material library', () {
    // The two libraries do not see each other's Material, Theme or Scaffold:
    // mixing them put an error box where the reader's page slider belongs.
    const bridges = {
      'lib/core/theme/app_material_theme.dart',
      'lib/core/localization/localization_delegates.dart',
    };
    final mixed = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !bridges.contains(f.path))
        .where((f) => f
            .readAsStringSync()
            .contains("import 'package:flutter/material.dart'"))
        .map((f) => f.path);
    expect(mixed, isEmpty);
  });
}
