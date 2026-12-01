import 'dart:math' as math;

import '../domain/cnc/tool_library.dart';
import '../domain/entities/document.dart';
import '../domain/entities/placement.dart';
import '../domain/entities/scene_node.dart';
import '../domain/laser/laser_models.dart';

/// Pure document edits. Each returns a new [Document]; none touch state, UI or the engine.
/// The Riverpod notifier only decides *when* to call these.
abstract final class DocumentOps {
  /// The ids that editing commands may change: everything except locked nodes and nodes inside locked groups.
  static Set<String> editable(Document d, Set<String> ids) => {for (final id in ids) if (!d.isEffectivelyLocked(id)) id};

  static Document add(Document d, SceneNode n) => d.copyWith(roots: [...d.roots, n]);

  static Document remove(Document d, Set<String> ids) => d.removeIds(editable(d, ids));

  static Document move(Document d, String id, {double dx = 0, double dy = 0, double dz = 0}) => d.isEffectivelyLocked(id)
      ? d
      : d.updateNode(id, (n) => n.withPlacement(n.placement.copyWith(x: n.placement.x + dx, y: n.placement.y + dy, z: n.placement.z + dz)));

  static Document setPlacement(Document d, String id, Placement p) => d.isEffectivelyLocked(id) ? d : d.updateNode(id, (n) => n.withPlacement(p));

  static Document toggleHole(Document d, Set<String> ids) {
    var out = d;
    for (final id in editable(d, ids)) {
      out = out.updateNode(id, (n) => n.withHole(!n.isHole));
    }
    return out;
  }

  static Document recolor(Document d, Set<String> ids, int color) {
    var out = d;
    for (final id in editable(d, ids)) {
      out = out.updateNode(id, (n) => n.withColor(color));
    }
    return out;
  }

  /// Groups top-level nodes in [ids] into one [GroupNode] placed where the first one was.
  /// Returns the document unchanged when fewer than two top-level nodes are selected.
  static Document group(Document d, Set<String> ids, {required String groupId, GroupOp op = GroupOp.union}) {
    ids = editable(d, ids);
    final picked = d.roots.where((n) => ids.contains(n.id)).toList();
    if (picked.length < 2) return d;
    final at = d.roots.indexWhere((n) => ids.contains(n.id));
    final g = GroupNode(id: groupId, name: 'Group', children: picked, op: op);
    final rest = d.roots.where((n) => !ids.contains(n.id)).toList();
    final insertAt = rest.length < at ? rest.length : at;
    return d.copyWith(roots: [...rest.sublist(0, insertAt), g, ...rest.sublist(insertAt)]);
  }

  /// Replaces a top-level group by its children, baking the group's placement into each child.
  /// Supports groups rotated about Z only; a group tilted about X or Y is left unchanged
  /// because its children's rotations cannot be expressed in the simple placement model.
  static Document ungroup(Document d, String groupId) {
    final i = d.roots.indexWhere((n) => n.id == groupId);
    if (i < 0 || d.isEffectivelyLocked(groupId)) return d;
    final g = d.roots[i];
    if (g is! GroupNode || g.placement.rx != 0 || g.placement.ry != 0) return d;
    final r = g.placement.rz * math.pi / 180;
    final (s, c) = (math.sin(r), math.cos(r));
    final kids = [
      for (final k in g.children)
        k.withPlacement(k.placement.copyWith(
          x: g.placement.x + k.placement.x * c - k.placement.y * s,
          y: g.placement.y + k.placement.x * s + k.placement.y * c,
          z: g.placement.z + k.placement.z,
          rz: k.placement.rz + g.placement.rz,
        )),
    ];
    return d.copyWith(roots: [...d.roots.sublist(0, i), ...kids, ...d.roots.sublist(i + 1)]);
  }

  /// Burn these nodes on laser layer [layer]. Unknown layers are ignored.
  static Document assignLayer(Document d, Set<String> ids, int layer) {
    if (d.laser.layer(layer) == null || ids.isEmpty) return d;
    final map = {...d.laser.layerOf, for (final id in ids) id: layer};
    return d.copyWith(laser: d.laser.copyWith(layerOf: map));
  }

  static Document updateLayer(Document d, LaserLayerSettings updated) => d.copyWith(
        laser: d.laser.copyWith(layers: [for (final l in d.laser.layers) l.index == updated.index ? updated : l]),
      );

  static Document setMachine(Document d, LaserMachine m) => d.copyWith(laser: d.laser.copyWith(machine: m));

  static Document setRaster(Document d, RasterAsset asset) => d.copyWith(laser: d.laser.copyWith(raster: asset));

  /// Changes how the loaded image is burned. No-op when no image is loaded.
  static Document updateRasterSettings(Document d, RasterSettings s) {
    final r = d.laser.raster;
    return r == null ? d : d.copyWith(laser: d.laser.copyWith(raster: r.withSettings(s)));
  }

  static Document clearRaster(Document d) => d.laser.raster == null ? d : d.copyWith(laser: d.laser.copyWith(clearRaster: true));

  static Document addTool(Document d, CncTool tool) =>
      d.tools.find(tool.id) != null ? d : d.copyWith(tools: d.tools.copyWith(tools: [...d.tools.tools, tool]));

  static Document updateTool(Document d, CncTool tool) =>
      d.copyWith(tools: d.tools.copyWith(tools: [for (final t in d.tools.tools) t.id == tool.id ? tool : t]));

  /// The last tool cannot be removed: a job always needs one.
  static Document removeTool(Document d, String id) =>
      d.tools.tools.length <= 1 ? d : d.copyWith(tools: d.tools.copyWith(tools: [for (final t in d.tools.tools) if (t.id != id) t]));

  /// Resizes an imported mesh. No-op for other node kinds or an unknown id.
  static Document resizeMesh(Document d, String id, {double? width, double? depth, double? height, bool keepAspect = false}) =>
      d.isEffectivelyLocked(id) ? d : d.updateNode(id, (n) => n is MeshNode ? n.resized(width: width, depth: depth, height: height, keepAspect: keepAspect) : n);

  /// Renames a node. Blank names are ignored. Allowed on locked nodes: a name is not geometry.
  static Document rename(Document d, String id, String name) {
    final n = name.trim();
    return n.isEmpty ? d : d.updateNode(id, (x) => x.withName(n));
  }

  static Document setHidden(Document d, String id, bool hidden) => d.updateNode(id, (n) => n.withHidden(hidden));
  static Document setLocked(Document d, String id, bool locked) => d.updateNode(id, (n) => n.withLocked(locked));

  /// Moves nodes by (dx, dy, dz), skipping locked ones. With [snap] > 0 each moved node's position is first
  /// moved by the delta and then rounded to the grid, so repeated nudges walk along grid lines.
  static Document nudge(Document d, Set<String> ids, {double dx = 0, double dy = 0, double dz = 0, double snap = 0}) {
    var out = d;
    for (final id in editable(d, ids)) {
      out = out.updateNode(id, (n) {
        final p = n.placement;
        double go(double v, double delta) => snap > 0 && delta != 0 ? Snap.round(v + delta, snap) : v + delta;
        return n.withPlacement(p.copyWith(x: go(p.x, dx), y: go(p.y, dy), z: go(p.z, dz)));
      });
    }
    return out;
  }
}

/// Grid snapping.
abstract final class Snap {
  /// Rounds [v] to the nearest multiple of [step] (no change for a non-positive step). Avoids -0.
  static double round(double v, double step) {
    if (step <= 0) return v;
    final r = (v / step).roundToDouble() * step;
    // clean up binary noise such as 0.30000000000000004
    final clean = double.parse(r.toStringAsFixed(9));
    return clean == 0 ? 0.0 : clean;
  }
}
