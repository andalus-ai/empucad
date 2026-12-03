import '../core/math/mat4.dart';
import '../domain/entities/document.dart';
import '../domain/entities/outline.dart';
import '../domain/entities/placement.dart';
import '../domain/entities/scene_node.dart';
import 'arrange.dart';
import 'mesh_tools.dart';
import 'node_bounds.dart';

enum MirrorAxis { x, y, z }

/// Where the mirror plane sits along its axis, relative to the selection.
enum MirrorPlane {
  /// Through the middle of the selection: flips it in place.
  center,

  /// Through the selection's high edge: a copy lands next to it on the positive side.
  positive,

  /// Through the low edge: a copy lands on the negative side.
  negative,

  /// Through the world origin.
  origin,
}

/// Mirroring nodes and selections.
///
/// A reflection has a negative determinant, which a placement (translation + rotation) cannot hold. It is
/// split instead into a proper placement and a flip of the node's own local X axis ([Mat4.decompose]):
/// `reflection * placement = placement' * flipX`. The box, cylinder, sphere and cone are symmetric about
/// local X, so the flip changes nothing and only the placement moves. Imported outlines and meshes really
/// are flipped (x negated, winding reversed), and a group flips each of its children in the group's frame.
abstract final class Mirror {
  static final Mat4 _flipX = Mat4.scaling(-1, 1, 1);

  /// Reflection across the plane `axis = c`.
  static Mat4 reflection(MirrorAxis axis, double c) => switch (axis) {
    MirrorAxis.x => Mat4.translation(c, 0, 0) * Mat4.scaling(-1, 1, 1) * Mat4.translation(-c, 0, 0),
    MirrorAxis.y => Mat4.translation(0, c, 0) * Mat4.scaling(1, -1, 1) * Mat4.translation(0, -c, 0),
    MirrorAxis.z => Mat4.translation(0, 0, c) * Mat4.scaling(1, 1, -1) * Mat4.translation(0, 0, -c),
  };

  static Placement _placementOf(Mat4 m) {
    final d = m.decompose();
    return Placement(x: d.tx, y: d.ty, z: d.tz, rx: d.rxDeg, ry: d.ryDeg, rz: d.rzDeg);
  }

  /// [n] reflected by the world-space reflection [r] (the node is assumed to sit at the top level).
  static SceneNode mirrored(SceneNode n, Mat4 r) => _flipGeometry(n.withPlacement(_placementOf(r * n.placement.toMatrix())));

  /// [n] mirrored across its own local plane x = 0 (used for the children of a mirrored group).
  static SceneNode _mirrorLocal(SceneNode n) => _flipGeometry(n.withPlacement(_placementOf(_flipX * n.placement.toMatrix())));

  /// The geometry-only part: what must change because the node's local X axis was flipped.
  static SceneNode _flipGeometry(SceneNode n) => switch (n) {
    ShapeNode() => n, // symmetric about local X
    GroupNode() => n.copyWith(children: [for (final c in n.children) _mirrorLocal(c)]),
    OutlineNode() => OutlineNode(
      id: n.id,
      name: n.name,
      height: n.height,
      placement: n.placement,
      isHole: n.isHole,
      color: n.color,
      hidden: n.hidden,
      locked: n.locked,
      shapes: [
        for (final s in n.shapes) ShapeOutlines([for (final o in s.outlines) _flipOutline(o)]),
      ],
    ),
    MeshNode() => MeshNode.fromMesh(
      id: n.id,
      name: n.name,
      mesh: MeshTools.flipX(n.mesh),
      sx: n.sx,
      sy: n.sy,
      sz: n.sz,
      placement: n.placement,
      isHole: n.isHole,
      color: n.color,
      hidden: n.hidden,
      locked: n.locked,
    ),
  };

  /// Negates x and reverses the point order so a ring keeps its winding.
  static Outline _flipOutline(Outline o) {
    final pts = <double>[];
    for (var i = o.points.length - 2; i >= 0; i -= 2) {
      pts
        ..add(-o.points[i])
        ..add(o.points[i + 1]);
    }
    return Outline(pts, closed: o.closed);
  }

  /// Mirror the selected top-level nodes. With [copy] the originals stay and mirrored copies (fresh ids,
  /// laser layers carried over) are added; without it they are flipped in place (locked nodes are skipped).
  static ArrangeResult apply(
    Document d,
    Set<String> ids, {
    required MirrorAxis axis,
    required MirrorPlane plane,
    required bool copy,
    required String Function() nextId,
  }) {
    final sel = [
      for (final n in d.roots)
        if (ids.contains(n.id)) n,
    ];
    if (sel.isEmpty) return ArrangeResult(d, const []);
    final bounds = NodeBounds.ofAll(sel);
    if (bounds == null) return ArrangeResult(d, const []);
    final c = switch ((axis, plane)) {
      (_, MirrorPlane.origin) => 0.0,
      (MirrorAxis.x, MirrorPlane.center) => bounds.centerX,
      (MirrorAxis.x, MirrorPlane.positive) => bounds.maxX,
      (MirrorAxis.x, MirrorPlane.negative) => bounds.minX,
      (MirrorAxis.y, MirrorPlane.center) => bounds.centerY,
      (MirrorAxis.y, MirrorPlane.positive) => bounds.maxY,
      (MirrorAxis.y, MirrorPlane.negative) => bounds.minY,
      (MirrorAxis.z, MirrorPlane.center) => (bounds.minZ + bounds.maxZ) / 2,
      (MirrorAxis.z, MirrorPlane.positive) => bounds.maxZ,
      (MirrorAxis.z, MirrorPlane.negative) => bounds.minZ,
    };
    final r = reflection(axis, c);

    if (!copy) {
      var out = d;
      final changed = <SceneNode>[];
      for (final n in sel) {
        if (d.isEffectivelyLocked(n.id)) continue;
        changed.add(n);
      }
      if (changed.isEmpty) return ArrangeResult(d, const []);
      final replace = {for (final n in changed) n.id: mirrored(n, r)};
      out = out.copyWith(roots: [for (final n in d.roots) replace[n.id] ?? n]);
      return ArrangeResult(out, const []);
    }

    final roots = [...d.roots];
    final created = <String>[];
    final layerOf = {...d.laser.layerOf};
    for (final n in sel) {
      final map = <String, String>{};
      final c0 = Arrange.clone(n, nextId, map);
      final m = mirrored(c0, r);
      roots.add(m);
      created.add(m.id);
      for (final e in map.entries) {
        final layer = d.laser.layerOf[e.key];
        if (layer != null) layerOf[e.value] = layer;
      }
    }
    final laser = layerOf.length == d.laser.layerOf.length ? d.laser : d.laser.copyWith(layerOf: layerOf);
    return ArrangeResult(d.copyWith(roots: roots, laser: laser), created);
  }
}
