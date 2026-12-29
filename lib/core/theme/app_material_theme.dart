// Legacy Material and material_ui have different Theme types. The app itself is
// all material_ui now, but some packages still draw legacy widgets, so both
// stay; this import is intentional. App code must import material_ui only: a
// legacy Slider inside a material_ui Scaffold finds no Material and breaks.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:material_ui/material_ui.dart' as mui;

import '../services/device_tier.dart';

/// Owns the app font for both Material widget families, including routes,
/// dialogs and sheets below the Navigator. Do not replace the legacy Theme
/// with another material_ui Theme: legacy widgets would fall back to Roboto.
class AppMaterialTheme extends mui.StatelessWidget {
  const AppMaterialTheme(
      {super.key, required this.isDark, required this.child});

  static const fontFamily = 'Gilroy';
  static const _seed = mui.Color(0xFFE8712C);

  final bool isDark;
  final mui.Widget child;

  static mui.ThemeData themeFor({required bool isDark}) => mui.ThemeData(
        colorScheme: mui.ColorScheme.fromSeed(
          seedColor: _seed,
          brightness: isDark ? mui.Brightness.dark : mui.Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: fontFamily,
        appBarTheme: const mui.AppBarTheme(
            elevation: 0, centerTitle: true, scrolledUnderElevation: 0),
        pageTransitionsTheme: DeviceTier.isLowEnd
            ? const mui.PageTransitionsTheme(builders: {
                mui.TargetPlatform.android: _LitePageTransitionsBuilder(),
              })
            : null,
      );

  @override
  mui.Widget build(mui.BuildContext context) => mui.Theme(
        data: themeFor(isDark: isDark),
        child: mui.Material(
          type: mui.MaterialType.transparency,
          child: legacy.Theme(
            data: legacy.ThemeData(
              colorScheme: legacy.ColorScheme.fromSeed(
                seedColor: _seed,
                brightness: isDark ? mui.Brightness.dark : mui.Brightness.light,
              ),
              useMaterial3: true,
              fontFamily: fontFamily,
              appBarTheme: const legacy.AppBarTheme(
                  elevation: 0, centerTitle: true, scrolledUnderElevation: 0),
              pageTransitionsTheme: DeviceTier.isLowEnd
                  ? const legacy.PageTransitionsTheme(builders: {
                      mui.TargetPlatform.android:
                          _LegacyLitePageTransitionsBuilder(),
                    })
                  : null,
            ),
            child: legacy.Material(
              type: legacy.MaterialType.transparency,
              child: child,
            ),
          ),
        ),
      );
}

class _LitePageTransitionsBuilder extends mui.PageTransitionsBuilder {
  const _LitePageTransitionsBuilder();

  @override
  mui.Widget buildTransitions<T>(
          mui.PageRoute<T> route,
          mui.BuildContext context,
          mui.Animation<double> animation,
          mui.Animation<double> secondaryAnimation,
          mui.Widget child) =>
      mui.FadeTransition(opacity: animation, child: child);
}

class _LegacyLitePageTransitionsBuilder extends legacy.PageTransitionsBuilder {
  const _LegacyLitePageTransitionsBuilder();

  @override
  mui.Widget buildTransitions<T>(
          mui.PageRoute<T> route,
          mui.BuildContext context,
          mui.Animation<double> animation,
          mui.Animation<double> secondaryAnimation,
          mui.Widget child) =>
      mui.FadeTransition(opacity: animation, child: child);
}
