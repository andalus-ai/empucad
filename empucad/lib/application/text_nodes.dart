import '../domain/entities/scene_node.dart';
import '../domain/entities/text_spec.dart';
import '../domain/ports/geometry_engine.dart';
import '../domain/ports/text_shaper.dart';

final class TextBuild {
  const TextBuild(this.node, this.warnings);
  final OutlineNode node;
  final List<String> warnings;
}

/// Makes and edits text nodes. A text node is an [OutlineNode] (so it extrudes, machines, burns, mirrors and
/// saves like any imported outline) that also remembers its [TextSpec], so it can be edited again.
final class TextNodes {
  const TextNodes(this._shaper);
  final TextShaper _shaper;

  /// A new text node, [thickness] mm thick. Throws [InvalidInputFailure] if the text cannot be drawn.
  Future<TextBuild> create(TextSpec spec, {required String id, double thickness = 2}) async {
    if (!thickness.isFinite || thickness <= 0) throw const InvalidInputFailure('Thickness must be greater than zero.');
    final shaped = await _shape(spec);
    return TextBuild(
      OutlineNode(id: id, name: spec.label, shapes: shaped.shapes, text: spec, height: thickness),
      _warnings(shaped),
    );
  }

  /// [node] with its outlines redrawn from [spec]. Position, thickness, colour, name (unless it was still the
  /// automatic one), hole, hidden and locked all stay as they were.
  Future<TextBuild> update(OutlineNode node, TextSpec spec) async {
    final old = node.text;
    if (old == null) throw const InvalidInputFailure('That object was not made from text.');
    final shaped = await _shape(spec);
    final autoName = node.name == old.label;
    return TextBuild(
      node.copyWith(shapes: shaped.shapes, text: spec, name: autoName ? spec.label : node.name),
      _warnings(shaped),
    );
  }

  Future<ShapedText> _shape(TextSpec spec) async {
    final problem = spec.validate();
    if (problem != null) throw InvalidInputFailure(problem);
    return _shaper.shape(spec);
  }

  static List<String> _warnings(ShapedText s) {
    if (s.missing.isEmpty) return const [];
    final one = s.missing.runes.length == 1;
    return ['This font has no ${one ? 'glyph' : 'glyphs'} for "${s.missing}", so ${one ? 'it was' : 'they were'} left out.'];
  }
}
