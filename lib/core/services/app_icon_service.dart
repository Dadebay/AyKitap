import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/snowfall.dart';

const _channel = MethodChannel('com.aykitap.aykitap/app_icon');

/// Gives the launcher icon its New Year hat in season and takes it off after.
/// The native sides (AppDelegate.swift, AppActivity.kt) skip it when the right
/// icon is already on.
Future<void> syncAppIcon() async {
  try {
    await _channel.invokeMethod<void>('setNewYear', kNewYearTheme);
  } on PlatformException catch (error) {
    debugPrint('App icon was not changed: $error');
  } on MissingPluginException {
    // Tests and platforms without a launcher icon.
  }
}
