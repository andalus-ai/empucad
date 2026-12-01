import 'dart:math' as math;

/// Design tokens: the only place spacing, sizes and colours are decided. Plain numbers (colours are
/// 0xAARRGGBB ints), so they are testable without Flutter; `presentation/design/` turns them into a theme.

/// 4-point spacing scale. Use these instead of literal numbers so layouts stay on one rhythm.
abstract final class Space {
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32;

  /// Gap between neighbouring fields in one row.
  static const double field = sm;
  static const List<double> scale = [xs, sm, md, lg, xl, xxl];
}

abstract final class Radii {
  static const double sm = 4, md = 8, lg = 12;
}

abstract final class Sizes {
  /// Smallest comfortable hit target for a pointer; touch layouts should use [touchTarget].
  static const double minTarget = 40, touchTarget = 48;

  /// Dense lists (object tree rows): still above the WCAG 2.5.8 minimum of 24 px.
  static const double denseTarget = 32;
  static const double toolbarHeight = 48, sidebarWidth = 340, dialogWidth = 420;
  static const double iconSm = 16, iconMd = 20, iconLg = 24;
}

/// Window widths (logical px) where the layout changes.
abstract final class Breakpoints {
  /// Below this the sidebar moves into a drawer.
  static const double sidebar = 900;
  static const double compact = 600, expanded = 1200;
}

enum NoticeKind { info, success, warning, error }

/// One colour theme. Every foreground/background pair that the UI uses is checked in tests against WCAG AA.
final class Palette {
  const Palette({
    required this.name,
    required this.background,
    required this.surface,
    required this.raised,
    required this.border,
    required this.controlBorder,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.info,
    required this.success,
    required this.warning,
    required this.danger,
  });

  final String name;

  /// [border] is for decorative dividers; [controlBorder] outlines inputs and must reach 3:1 on the surface.
  final int background, surface, raised, border, controlBorder, text, textMuted, accent, onAccent, info, success, warning, danger;

  int colorOf(NoticeKind k) => switch (k) {
    NoticeKind.info => info,
    NoticeKind.success => success,
    NoticeKind.warning => warning,
    NoticeKind.error => danger,
  };

  /// Background of a notice: its colour faintly tinting the surface, so text on it stays readable.
  int noticeBackground(NoticeKind k) => Contrast.blend(colorOf(k), surface, 0.14);

  /// Every colour the UI draws text on, for tests.
  List<int> get textBackgrounds => [background, surface, raised];

  static const dark = Palette(
    name: 'dark',
    background: 0xFF14171B,
    surface: 0xFF1B1F25,
    raised: 0xFF242A32,
    border: 0xFF39414C,
    controlBorder: 0xFF7E8A99,
    text: 0xFFE8EBF0,
    textMuted: 0xFFA9B2BF,
    accent: 0xFF6AA6FF,
    onAccent: 0xFF0B1220,
    info: 0xFF6AA6FF,
    success: 0xFF4CC38A,
    warning: 0xFFF2B84B,
    danger: 0xFFFF7B7B,
  );

  static const light = Palette(
    name: 'light',
    background: 0xFFF4F6F9,
    surface: 0xFFFFFFFF,
    raised: 0xFFECEFF4,
    border: 0xFFD3D9E2,
    controlBorder: 0xFF6A7585,
    text: 0xFF141922,
    textMuted: 0xFF4A5564,
    accent: 0xFF1860D6,
    onAccent: 0xFFFFFFFF,
    info: 0xFF1860D6,
    success: 0xFF16703F,
    warning: 0xFF8A5400,
    danger: 0xFFB3261E,
  );
}

/// WCAG 2.x contrast maths.
abstract final class Contrast {
  static double _lin(int channel) {
    final c = channel / 255.0;
    return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  /// Relative luminance of an opaque colour.
  static double luminance(int argb) => 0.2126 * _lin((argb >> 16) & 0xFF) + 0.7152 * _lin((argb >> 8) & 0xFF) + 0.0722 * _lin(argb & 0xFF);

  /// Contrast ratio, 1 (identical) to 21 (black on white). AA needs 4.5 for body text, 3 for large text
  /// and for the parts of controls that must be seen.
  static double ratio(int a, int b) {
    final la = luminance(a), lb = luminance(b);
    final hi = math.max(la, lb), lo = math.min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
  }

  /// `fg` drawn over `bg` at opacity [alpha] (0..1), as an opaque colour.
  static int blend(int fg, int bg, double alpha) {
    int mix(int shift) => ((((fg >> shift) & 0xFF) * alpha + ((bg >> shift) & 0xFF) * (1 - alpha)).round()).clamp(0, 255);
    return 0xFF000000 | (mix(16) << 16) | (mix(8) << 8) | mix(0);
  }
}
