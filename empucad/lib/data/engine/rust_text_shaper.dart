import 'dart:typed_data';

import 'package:empucad_engine/empucad_engine.dart' as rust;

import '../../domain/entities/text_spec.dart' as domain;
import '../../domain/ports/geometry_engine.dart';
import '../../domain/ports/text_shaper.dart';
import 'outline_mapping.dart';

/// [TextShaper] backed by the Rust engine and a font file. The font bytes are loaded once, on first use.
final class RustTextShaper implements TextShaper {
  RustTextShaper(this._loadFont);
  final Future<Uint8List> Function() _loadFont;
  Uint8List? _font;

  @override
  Future<ShapedText> shape(domain.TextSpec spec) async {
    final font = _font ??= await _loadFont();
    try {
      final r = await rust.makeTextOutlines(
        font: font,
        request: rust.TextRequest(
          text: spec.text,
          sizeMm: spec.sizeMm,
          letterSpacingMm: spec.letterSpacingMm,
          lineSpacing: spec.lineSpacing,
          align: switch (spec.align) {
            domain.TextAlign.left => rust.TextAlignSpec.left,
            domain.TextAlign.center => rust.TextAlignSpec.center,
            domain.TextAlign.right => rust.TextAlignSpec.right,
          },
          toleranceMm: 0.02,
        ),
      );
      return ShapedText(
        shapes: [for (final s in r.shapes) OutlineMapping.shapeFromRust(s)],
        widthMm: r.widthMm,
        heightMm: r.heightMm,
        missing: r.missing,
      );
    } on rust.EngineApiError catch (e) {
      throw InvalidInputFailure(e.detail);
    }
  }
}
