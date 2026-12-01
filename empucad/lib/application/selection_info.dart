import '../domain/entities/document.dart';
import '../domain/entities/scene_node.dart';
import 'node_bounds.dart';
import 'outliner.dart';

/// What the status bar says about the selection: how many, how big, and any caveat.
final class SelectionInfo {
  const SelectionInfo({required this.count, required this.bounds, required this.text, this.note});
  final int count;

  /// World bounds of everything selected, or null for an empty selection.
  final Bounds? bounds;

  /// One line, e.g. `Box  20 x 20 x 20 mm` or `3 selected  60 x 40 x 20 mm`.
  final String text;

  /// A caveat worth showing next to it (locked, hidden), or null.
  final String? note;

  static SelectionInfo of(Document doc, Set<String> ids) {
    final nodes = [for (final id in ids) doc.find(id)].whereType<SceneNode>().toList();
    if (nodes.isEmpty) return const SelectionInfo(count: 0, bounds: null, text: 'Nothing selected');
    Bounds? all;
    for (final id in ids) {
      final b = NodeBounds.worldOf(doc, id);
      if (b != null) all = all == null ? b : all.union(b);
    }
    final size = all == null ? '' : '  ${formatMm(all.width)} x ${formatMm(all.depth)} x ${formatMm(all.height)} mm';
    final name = nodes.length == 1 ? Outliner.kindLabel(nodes.single) : '${nodes.length} selected';
    final locked = ids.where(doc.isEffectivelyLocked).length;
    final hidden = ids.where(doc.isEffectivelyHidden).length;
    final notes = [
      if (locked > 0) locked == nodes.length ? 'locked' : '$locked locked',
      if (hidden > 0) hidden == nodes.length ? 'hidden' : '$hidden hidden',
    ];
    return SelectionInfo(count: nodes.length, bounds: all, text: '$name$size', note: notes.isEmpty ? null : notes.join(', '));
  }

  /// 20 -> "20", 20.5 -> "20.5", 20.456 -> "20.46": at most two decimals, no trailing zeros.
  static String formatMm(double v) {
    if (!v.isFinite) return '?';
    final s = v.toStringAsFixed(2);
    final t = s.contains('.') ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : s;
    return t == '-0' ? '0' : t;
  }
}
