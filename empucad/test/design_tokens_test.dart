import 'package:empucad/core/design/tokens.dart';
import 'package:test/test.dart';

void main() {
  group('contrast maths', () {
    test('black on white is 21:1, identical colours are 1:1, and order does not matter', () {
      expect(Contrast.ratio(0xFF000000, 0xFFFFFFFF), closeTo(21, 1e-9));
      expect(Contrast.ratio(0xFF336699, 0xFF336699), closeTo(1, 1e-9));
      expect(Contrast.ratio(0xFF123456, 0xFFABCDEF), closeTo(Contrast.ratio(0xFFABCDEF, 0xFF123456), 1e-12));
    });

    test('matches published WCAG reference values', () {
      expect(Contrast.ratio(0xFF777777, 0xFFFFFFFF), closeTo(4.48, 0.01)); // #777 on white is the classic just-fails-AA grey
      expect(Contrast.ratio(0xFF767676, 0xFFFFFFFF), closeTo(4.54, 0.01)); // #767676 is the lightest grey that passes AA
    });

    test('blend mixes by opacity', () {
      expect(Contrast.blend(0xFFFF0000, 0xFF000000, 1), 0xFFFF0000);
      expect(Contrast.blend(0xFFFF0000, 0xFF000000, 0), 0xFF000000);
      expect(Contrast.blend(0xFFFFFFFF, 0xFF000000, 0.5), 0xFF808080);
    });
  });

  for (final p in [Palette.dark, Palette.light]) {
    group('${p.name} palette meets WCAG AA', () {
      test('body text and muted text are readable on every surface (4.5:1)', () {
        for (final bg in p.textBackgrounds) {
          expect(Contrast.ratio(p.text, bg), greaterThan(4.5), reason: 'text on ${bg.toRadixString(16)}');
          expect(Contrast.ratio(p.textMuted, bg), greaterThan(4.5), reason: 'muted on ${bg.toRadixString(16)}');
        }
      });

      test('text on an accent button is readable (4.5:1) and the accent itself shows on the surface (3:1)', () {
        expect(Contrast.ratio(p.onAccent, p.accent), greaterThan(4.5));
        for (final bg in p.textBackgrounds) {
          expect(Contrast.ratio(p.accent, bg), greaterThan(3.0), reason: 'accent on ${bg.toRadixString(16)}');
        }
      });

      test('every status colour works as text/icon on the surface (4.5:1), so colour-only cues are not needed', () {
        for (final k in NoticeKind.values) {
          expect(Contrast.ratio(p.colorOf(k), p.surface), greaterThan(4.5), reason: '$k on surface');
          expect(Contrast.ratio(p.colorOf(k), p.background), greaterThan(4.5), reason: '$k on background');
        }
      });

      test('text stays readable on every notice background (4.5:1), and the notice colour on its own tint (3:1)', () {
        for (final k in NoticeKind.values) {
          final bg = p.noticeBackground(k);
          expect(Contrast.ratio(p.text, bg), greaterThan(4.5), reason: '$k text');
          expect(Contrast.ratio(p.colorOf(k), bg), greaterThan(3.0), reason: '$k icon');
        }
      });

      test('input outlines reach 3:1 on the surface and on raised panels; dividers are subtler but still visible', () {
        expect(Contrast.ratio(p.controlBorder, p.surface), greaterThan(3.0));
        expect(Contrast.ratio(p.controlBorder, p.raised), greaterThan(3.0));
        expect(Contrast.ratio(p.border, p.surface), greaterThan(1.1));
        expect(Contrast.ratio(p.border, p.surface) < Contrast.ratio(p.controlBorder, p.surface), isTrue, reason: 'dividers must be quieter than control outlines');
      });

      test('surfaces are distinguishable layers', () {
        expect(p.background == p.surface, isFalse);
        expect(p.surface == p.raised, isFalse);
      });
    });
  }

  test('the two themes are not accidentally the same', () {
    expect(Palette.dark.background == Palette.light.background, isFalse);
    expect(Contrast.luminance(Palette.dark.background), lessThan(Contrast.luminance(Palette.dark.text)));
    expect(Contrast.luminance(Palette.light.background), greaterThan(Contrast.luminance(Palette.light.text)));
  });

  test('spacing is a 4-point scale in ascending order, and breakpoints ascend', () {
    expect(Space.scale.every((v) => v % 4 == 0), isTrue);
    for (var i = 1; i < Space.scale.length; i++) {
      expect(Space.scale[i], greaterThan(Space.scale[i - 1]));
    }
    expect(Breakpoints.compact, lessThan(Breakpoints.sidebar));
    expect(Breakpoints.sidebar, lessThan(Breakpoints.expanded));
    expect(Sizes.minTarget <= Sizes.touchTarget, isTrue);
  });
}
