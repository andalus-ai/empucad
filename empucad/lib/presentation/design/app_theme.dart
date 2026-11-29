import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

/// Builds the app's [ThemeData] from the [Palette] tokens. Deliberately small: only the colour scheme,
/// background and density are set globally. Everything else is styled by the components in
/// `design/`, so it does not depend on Material component-theme types that change between Flutter versions.
abstract final class AppTheme {
  static ThemeData get dark => of(Palette.dark, Brightness.dark);
  static ThemeData get light => of(Palette.light, Brightness.light);

  static ThemeData of(Palette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: Color(p.accent),
      onPrimary: Color(p.onAccent),
      secondary: Color(p.accent),
      onSecondary: Color(p.onAccent),
      error: Color(p.danger),
      onError: Color(p.onAccent),
      surface: Color(p.surface),
      onSurface: Color(p.text),
      onSurfaceVariant: Color(p.textMuted),
      surfaceContainerHighest: Color(p.raised),
      outline: Color(p.controlBorder),
      outlineVariant: Color(p.border),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Color(p.background),
      // a CAD workspace is dense; touch layouts still get Sizes.touchTarget from AppIconButton
      visualDensity: VisualDensity.compact,
    );
  }
}
