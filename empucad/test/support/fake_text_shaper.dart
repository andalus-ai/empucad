import 'package:empucad/domain/entities/outline.dart';
import 'package:empucad/domain/entities/text_spec.dart';
import 'package:empucad/domain/ports/geometry_engine.dart';
import 'package:empucad/domain/ports/text_shaper.dart';

/// One rectangle per visible character, 0.5 x size wide and 1 x size tall, so tests can check what was asked.
final class FakeTextShaper implements TextShaper {
  final List<TextSpec> calls = [];

  /// Characters this fake pretends the font lacks.
  String lacking = '';

  @override
  Future<ShapedText> shape(TextSpec spec) async {
    calls.add(spec);
    final shapes = <ShapeOutlines>[];
    var missing = '';
    var x = 0.0;
    for (final ch in spec.text.runes.map(String.fromCharCode)) {
      if (ch == '\n' || ch.trim().isEmpty) {
        x += spec.sizeMm * 0.6;
        continue;
      }
      if (lacking.contains(ch)) {
        if (!missing.contains(ch)) missing += ch;
        continue;
      }
      final w = spec.sizeMm * 0.5, h = spec.sizeMm;
      shapes.add(ShapeOutlines([Outline([x, 0, x + w, 0, x + w, h, x, h])]));
      x += spec.sizeMm * 0.6 + spec.letterSpacingMm;
    }
    if (shapes.isEmpty) throw const InvalidInputFailure('the text has no visible characters');
    return ShapedText(shapes: shapes, widthMm: x, heightMm: spec.sizeMm, missing: missing);
  }
}
