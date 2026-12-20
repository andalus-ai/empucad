import '../domain/entities/document.dart';
import '../domain/entities/scene_node.dart';

/// One visible line of the object list.
final class OutlinerRow {
  const OutlinerRow({
    required this.node,
    required this.depth,
    required this.hasChildren,
    required this.expanded,
    required this.hiddenByAncestor,
    required this.lockedByAncestor,
  });
  final SceneNode node;
  final int depth;
  final bool hasChildren, expanded;

  /// True when an enclosing group is hidden / locked, so this node is too even if its own flag is off.
  final bool hiddenByAncestor, lockedByAncestor;

  bool get effectivelyHidden => node.hidden || hiddenByAncestor;
  bool get effectivelyLocked => node.locked || lockedByAncestor;
}

/// Flattens the design tree into the rows of the object list.
abstract final class Outliner {
  /// Depth-first rows in document order. Groups whose id is in [collapsed] show no children.
  static List<OutlinerRow> rows(Document doc, {Set<String> collapsed = const {}}) {
    final out = <OutlinerRow>[];
    void walk(List<SceneNode> nodes, int depth, bool hid, bool lock) {
      for (final n in nodes) {
        final isGroup = n is GroupNode;
        final open = isGroup && !collapsed.contains(n.id);
        out.add(
          OutlinerRow(
            node: n,
            depth: depth,
            hasChildren: isGroup && n.children.isNotEmpty,
            expanded: open,
            hiddenByAncestor: hid,
            lockedByAncestor: lock,
          ),
        );
        if (n is GroupNode && open) walk(n.children, depth + 1, hid || n.hidden, lock || n.locked);
      }
    }

    walk(doc.roots, 0, false, false);
    return out;
  }

  /// Short human label for a node's kind.
  static String kindLabel(SceneNode n) => switch (n) {
    ShapeNode() => switch (n.kind) {
      ShapeKind.box => 'Box',
      ShapeKind.cylinder => 'Cylinder',
      ShapeKind.sphere => 'Sphere',
      ShapeKind.cone => 'Cone',
    },
    GroupNode() => switch (n.op) {
      GroupOp.union => 'Group (union)',
      GroupOp.intersect => 'Group (intersect)',
      GroupOp.bundle => 'Group (bundle)',
    },
    OutlineNode() => n.text != null ? 'Text' : 'Imported outline',
    MeshNode() => 'Imported mesh',
  };
}
