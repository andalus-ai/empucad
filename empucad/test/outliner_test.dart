import 'package:empucad/application/arrange.dart';
import 'package:empucad/application/document_ops.dart';
import 'package:empucad/application/footprint.dart';
import 'package:empucad/application/node_bounds.dart';
import 'package:empucad/application/outliner.dart';
import 'package:empucad/application/picking.dart';
import 'package:empucad/application/scene_evaluator.dart';
import 'package:empucad/application/selection_info.dart';
import 'package:empucad/core/math/vec3.dart';
import 'package:empucad/data/codec/document_codec.dart';
import 'package:empucad/domain/entities/document.dart';
import 'package:empucad/domain/entities/placement.dart';
import 'package:empucad/domain/entities/scene_node.dart';
import 'package:empucad/presentation/viewport/orbit_camera.dart';
import 'package:test/test.dart';

import 'support/fake_geometry_engine.dart';

ShapeNode box(String id, {double x = 0, double y = 0, double w = 10, double d = 10, double h = 10, bool hidden = false, bool locked = false, ShapeKind kind = ShapeKind.box}) =>
    ShapeNode(id: id, name: id, kind: kind, width: w, depth: d, height: h, placement: Placement(x: x, y: y), hidden: hidden, locked: locked);

String Function() counter() {
  var n = 0;
  return () => 'n${++n}';
}

void main() {
  group('hidden', () {
    test('a hidden root and a hidden child produce no mesh; revealing brings them back', () async {
      final engine = FakeGeometryEngine();
      final ev = SceneEvaluator(engine);
      var d = Document(roots: [box('a', hidden: true), box('b', x: 30), GroupNode(id: 'g', name: 'g', children: [box('k1'), box('k2', x: 20, hidden: true)])]);
      var items = (await ev.evaluate(d)).items;
      expect(items.map((i) => i.nodeId).toSet(), {'b', 'g'}, reason: 'k2 hidden so the group is only k1 (one solid, no boolean)');
      expect(engine.booleanCalls, isEmpty);

      d = DocumentOps.setHidden(d, 'k2', false);
      items = (await ev.evaluate(d)).items;
      expect(engine.booleanCalls, hasLength(1), reason: 'revealing k2 changed what the group is built from, so it recomputed');
      expect(engine.booleanCalls.single.solids, 2);
      expect(items.map((i) => i.nodeId).toSet(), {'b', 'g'});
    });

    test('everything inside a hidden group disappears, even children that are not hidden themselves', () async {
      final d = Document(roots: [GroupNode(id: 'g', name: 'g', hidden: true, children: [box('k')]), box('b')]);
      final items = (await SceneEvaluator(FakeGeometryEngine()).evaluate(d)).items;
      expect(items.map((i) => i.nodeId), ['b']);
      expect(d.isEffectivelyHidden('k'), isTrue);
      expect(d.find('k')!.hidden, isFalse);
    });

    test('hidden shapes are not machined or burned, and not exported', () async {
      final d = Document(roots: [box('a'), box('b', x: 40, hidden: true), GroupNode(id: 'g', name: 'g', hidden: true, children: [box('k', x: 80)])]);
      expect(Footprint.of(d), hasLength(1));
      final engine = FakeGeometryEngine();
      final mesh = await SceneEvaluator(engine).combinedSolid(d);
      expect(mesh, isNotNull);
      expect(engine.booleanCalls, isEmpty, reason: 'only one visible solid, nothing to union');
    });

    test('hiding does not change a shape\'s colour, name or lock', () {
      final d = DocumentOps.setHidden(Document(roots: [box('a', locked: true)]), 'a', true);
      final n = d.find('a')!;
      expect([n.hidden, n.locked, n.name], [true, true, 'a']);
    });
  });

  group('locked', () {
    final base = Document(roots: [box('free'), box('lock', x: 30, locked: true), GroupNode(id: 'lg', name: 'lg', locked: true, children: [box('inner', x: 60)])]);

    test('effective lock follows the enclosing group', () {
      expect([base.isEffectivelyLocked('free'), base.isEffectivelyLocked('lock'), base.isEffectivelyLocked('inner'), base.find('inner')!.locked], [false, true, true, false]);
      expect(base.isEffectivelyLocked('missing'), isFalse);
    });

    test('delete, move, placement, hole, colour, resize and ungroup all leave locked nodes alone', () {
      expect(DocumentOps.remove(base, {'lock', 'inner', 'free'}).allNodes.map((n) => n.id).toSet(), {'lock', 'lg', 'inner'});
      expect(DocumentOps.move(base, 'lock', dx: 5).find('lock')!.placement.x, 30);
      expect(DocumentOps.move(base, 'inner', dx: 5).find('inner')!.placement.x, 60);
      expect(DocumentOps.move(base, 'free', dx: 5).find('free')!.placement.x, 5);
      expect(DocumentOps.setPlacement(base, 'lock', const Placement(x: 1)).find('lock')!.placement.x, 30);
      expect(DocumentOps.toggleHole(base, {'lock', 'free'}).find('lock')!.isHole, isFalse);
      expect(DocumentOps.toggleHole(base, {'lock', 'free'}).find('free')!.isHole, isTrue);
      expect(DocumentOps.recolor(base, {'lock'}, 0xFF000000).find('lock')!.color == 0xFF000000, isFalse, reason: 'colour unchanged');
      expect(identical(DocumentOps.ungroup(base, 'lg'), base), isTrue);
    });

    test('grouping skips locked nodes: two locked nodes cannot be grouped', () {
      final d = Document(roots: [box('a', locked: true), box('b', locked: true), box('c')]);
      expect(identical(DocumentOps.group(d, {'a', 'b'}, groupId: 'g'), d), isTrue);
      expect(DocumentOps.group(d, {'a', 'c'}, groupId: 'g').roots.map((n) => n.id), ['a', 'b', 'c'], reason: 'one free node is not enough to group');
    });

    test('align moves only unlocked nodes but still uses locked ones as the reference', () {
      final d = Document(roots: [box('lockedRef', x: -50, locked: true), box('mover', x: 20)]);
      final r = Arrange.align(d, {'lockedRef', 'mover'}, AlignMode.left);
      expect(r.find('lockedRef')!.placement.x, -50);
      expect(r.find('mover')!.placement.x, -50);
    });

    test('renaming, hiding and unlocking still work on a locked node', () {
      var d = DocumentOps.rename(base, 'lock', '  Backdrop ');
      expect(d.find('lock')!.name, 'Backdrop');
      expect(identical(DocumentOps.rename(d, 'lock', '   '), d), isTrue, reason: 'blank names are ignored');
      d = DocumentOps.setLocked(d, 'lock', false);
      expect(DocumentOps.move(d, 'lock', dx: 5).find('lock')!.placement.x, 35, reason: 'unlocked, so it moves');
    });

    test('a click skips locked shapes and lands on the one behind them', () async {
      final d = Document(roots: [box('front', locked: true, w: 40, d: 40), box('behind', x: 0, y: -0, h: 10)]);
      final items = (await SceneEvaluator(FakeGeometryEngine()).evaluate(d)).items;
      const cam = OrbitCamera(target: Vec3(0, 0, 5), distance: 100, azimuthDeg: 0, elevationDeg: 0);
      final ray = cam.rayFor(400, 300, 800, 600);
      expect(Picker.pick(ray, items)!.nodeId, 'front');
      expect(Picker.pickUnlocked(ray, items, d)!.nodeId, 'behind');
      expect(Picker.pickUnlocked(ray, items, DocumentOps.setLocked(d, 'behind', true)), isNull);
    });
  });

  group('saving', () {
    test('both flags survive save and open, on shapes and groups', () {
      final d = Document(roots: [box('a', hidden: true), GroupNode(id: 'g', name: 'g', locked: true, children: [box('k', hidden: true, locked: true)])]);
      final back = DocumentCodec.decode(DocumentCodec.encode(d));
      expect([back.find('a')!.hidden, back.find('a')!.locked], [true, false]);
      expect([back.find('g')!.hidden, back.find('g')!.locked], [false, true]);
      expect([back.find('k')!.hidden, back.find('k')!.locked], [true, true]);
      expect(back.roots.map((n) => n.geometryKey), d.roots.map((n) => n.geometryKey));
    });

    test('plain nodes write neither key, so older files and diffs stay clean', () {
      final text = DocumentCodec.encode(Document(roots: [box('a')]));
      expect(text.contains('"hidden"'), isFalse);
      expect(text.contains('"locked"'), isFalse);
    });

    test('duplicating keeps the flags', () {
      final r = Arrange.duplicate(Document(roots: [box('a', hidden: true, locked: true)]), {'a'}, nextId: counter());
      final c = r.document.find(r.newIds.single)!;
      expect([c.hidden, c.locked], [true, true]);
    });
  });

  group('Outliner rows', () {
    final d = Document(roots: [
      box('a'),
      GroupNode(id: 'g', name: 'g', hidden: true, locked: true, children: [box('k1'), GroupNode(id: 'g2', name: 'g2', children: [box('deep')])]),
      box('z'),
    ]);

    test('depth-first with depths, and the inherited flags are reported', () {
      final rows = Outliner.rows(d);
      expect(rows.map((r) => r.node.id), ['a', 'g', 'k1', 'g2', 'deep', 'z']);
      expect(rows.map((r) => r.depth), [0, 0, 1, 1, 2, 0]);
      final deep = rows.firstWhere((r) => r.node.id == 'deep');
      expect([deep.hiddenByAncestor, deep.lockedByAncestor, deep.effectivelyHidden, deep.effectivelyLocked, deep.node.hidden], [true, true, true, true, false]);
      expect(rows.first.effectivelyHidden, isFalse);
    });

    test('collapsing a group hides its descendants and reports hasChildren / expanded', () {
      final rows = Outliner.rows(d, collapsed: {'g'});
      expect(rows.map((r) => r.node.id), ['a', 'g', 'z']);
      final g = rows[1];
      expect([g.hasChildren, g.expanded], [true, false]);
      expect(Outliner.rows(d).firstWhere((r) => r.node.id == 'a').hasChildren, isFalse);
      expect(Outliner.rows(Document(roots: [GroupNode(id: 'e', name: 'e', children: const [])])).single.hasChildren, isFalse);
    });

    test('kind labels are readable for every node type', () {
      expect(Outliner.kindLabel(box('a')), 'Box');
      expect(Outliner.kindLabel(box('a', kind: ShapeKind.cone)), 'Cone');
      expect(Outliner.kindLabel(GroupNode(id: 'g', name: 'g', children: const [], op: GroupOp.intersect)), 'Group (intersect)');
    });
  });

  group('SelectionInfo', () {
    test('one shape: its kind and size; several: a count and the combined size', () {
      final d = Document(roots: [box('a', w: 20, d: 10, h: 5), box('b', x: 40, w: 10, d: 10, h: 30)]);
      expect(SelectionInfo.of(d, {'a'}).text, 'Box  20 x 10 x 5 mm');
      final both = SelectionInfo.of(d, {'a', 'b'});
      expect(both.count, 2);
      expect(both.text, '2 selected  55 x 10 x 30 mm');
      expect(SelectionInfo.of(d, {}).text, 'Nothing selected');
      expect(SelectionInfo.of(d, {'missing'}).count, 0);
    });

    test('a node inside a moved, rotated group reports its WORLD size', () {
      final g = GroupNode(id: 'g', name: 'g', placement: const Placement(x: 100, rz: 90), children: [box('k', w: 40, d: 10, h: 10)]);
      final info = SelectionInfo.of(Document(roots: [g]), {'k'});
      expect(info.text, 'Box  10 x 40 x 10 mm', reason: 'rotated 90 degrees: width and depth swap');
      final b = NodeBounds.worldOf(Document(roots: [g]), 'k')!;
      expect(b.centerX, closeTo(100, 1e-9));
    });

    test('notes say when everything or only some of the selection is locked or hidden', () {
      final d = Document(roots: [box('a', locked: true), box('b', hidden: true), box('c')]);
      expect(SelectionInfo.of(d, {'a'}).note, 'locked');
      expect(SelectionInfo.of(d, {'a', 'b', 'c'}).note, '1 locked, 1 hidden');
      expect(SelectionInfo.of(d, {'c'}).note, isNull);
    });

    test('numbers are trimmed to two decimals without trailing zeros', () {
      expect([20.0, 20.5, 20.456, 20.004, -0.001, 1234.5].map(SelectionInfo.formatMm), ['20', '20.5', '20.46', '20', '0', '1234.5']);
      expect(SelectionInfo.formatMm(double.nan), '?');
    });
  });

  group('nudge and snap', () {
    test('Snap.round rounds to the grid, tolerates a zero step, and cleans binary noise and negative zero', () {
      expect(Snap.round(1.3, 1), 1);
      expect(Snap.round(1.5, 1), 2);
      expect(Snap.round(7.2, 2.5), 7.5);
      expect(Snap.round(0.30000000000000004, 0.1), 0.3);
      expect(Snap.round(-0.2, 1).toString(), '0.0', reason: 'no -0.0');
      expect(Snap.round(3.14, 0), 3.14);
      expect(Snap.round(3.14, -1), 3.14);
    });

    test('nudge adds the delta; with snap it lands on grid lines and only moves the axes that were nudged', () {
      final d = Document(roots: [ShapeNode(id: 'a', name: 'a', kind: ShapeKind.box, width: 1, depth: 1, height: 1, placement: const Placement(x: 0.3, y: 7.7, z: 0))]);
      final plain = DocumentOps.nudge(d, {'a'}, dx: 1).find('a')!.placement;
      expect([plain.x, plain.y], [1.3, 7.7]);
      final snapped = DocumentOps.nudge(d, {'a'}, dx: 1, snap: 1).find('a')!.placement;
      expect([snapped.x, snapped.y], [1, 7.7], reason: 'y was not nudged so it is not snapped');
      var walk = d;
      for (var i = 0; i < 3; i++) {
        walk = DocumentOps.nudge(walk, {'a'}, dx: 5, snap: 5);
      }
      expect(walk.find('a')!.placement.x, 15);
    });

    test('nudge skips locked nodes and handles several at once', () {
      final d = Document(roots: [box('a'), box('b', locked: true), box('c', x: 4)]);
      final r = DocumentOps.nudge(d, {'a', 'b', 'c'}, dy: -2);
      expect([r.find('a')!.placement.y, r.find('b')!.placement.y, r.find('c')!.placement.y], [-2, 0, -2]);
    });
  });
}
