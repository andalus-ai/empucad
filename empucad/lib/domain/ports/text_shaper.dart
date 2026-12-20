import '../entities/outline.dart';
import '../entities/text_spec.dart';

final class ShapedText {
  const ShapedText({required this.shapes, required this.widthMm, required this.heightMm, this.missing = ''});

  /// One entry per drawn glyph (outer rings plus holes). Origin at the bottom-left of the text, Y up, mm.
  final List<ShapeOutlines> shapes;
  final double widthMm, heightMm;

  /// Characters the font has no glyph for.
  final String missing;
}

/// Turns text into outlines. The Rust adapter lives in `data/`. Throws `InvalidInputFailure` (from the
/// geometry port) for text that cannot be drawn.
abstract interface class TextShaper {
  Future<ShapedText> shape(TextSpec spec);
}
