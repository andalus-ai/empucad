import 'dart:math' as math;
import 'dart:typed_data';

import 'package:empucad/application/footprint.dart';
import 'package:empucad/application/mesh_tools.dart';
import 'package:empucad/application/mirror.dart';
import 'package:empucad/application/node_bounds.dart';
import 'package:empucad/application/scene_evaluator.dart';
import 'package:empucad/core/math/mat4.dart';
import 'package:empucad/domain/entities/document.dart';
import 'package:empucad/domain/entities/mesh_data.dart';
import 'package:empucad/domain/entities/outline.dart';
import 'package:empucad/domain/entities/placement.dart';
import 'package:empucad/domain/entities/scene_node.dart';
import 'package:test/test.dart';

import 'support/fake_geometry_engine.dart';

typedef P3 = (double, double, double);

String Function() counter() {
  var n = 0;
  return () => 'm${++n}';
}

double r4(double v) {
  final x = (v * 1e4).round() / 1e4;
  return x == 0 ? 0.0 : x;
}

/// True when both lists hold the same points, in any order, each matched within [eps] mm. (Rounding both
/// sides and comparing breaks for values that straddle a rounding boundary, and the meshes are float32.)
bool samePoints(Iterable<P3> a, Iterable<P3> b, {double eps = 2e-3}) {
  final rest = b.toList();
  for (final p in a) {
    final i = rest.indexWhere((q) => (p.$1 - q.$1).abs() < eps && (p.$2 - q.$2).abs() < eps && (p.$3 - q.$3).abs() < eps);
    if (i < 0) return false;
    rest.removeAt(i);
  }
  return rest.isEmpty;
}

/// Every vertex of every drawn mesh, in world space.
Future<List<P3>> worldVerts(Document d) async {
  final items = (await SceneEvaluator(FakeGeometryEngine()).evaluate(d)).items;
  return [
    for (final i in items)
      for (var k = 0; k + 2 < i.mesh.positions.length; k += 3)
        (i.mesh.positions[k].toDouble(), i.mesh.positions[k + 1].toDouble(), i.mesh.positions[k + 2].toDouble()),
  ];
}

Future<double> signedVolume(Document d) async {
  final items = (await SceneEvaluator(FakeGeometryEngine()).evaluate(d)).items;
  var v = 0.0;
  for (final i in items) {
    final p = i.mesh.positions, t = i.mesh.indices;
    for (var k = 0; k + 2 < t.length; k += 3) {
      final a = t[k] * 3, b = t[k + 1] * 3, c = t[k + 2] * 3;
      v +=
          (p[a] * (p[b + 1] * p[c + 2] - p[b + 2] * p[c + 1]) -
              p[a + 1] * (p[b] * p[c + 2] - p[b + 2] * p[c]) +
              p[a + 2] * (p[b] * p[c + 1] - p[b + 1] * p[c])) /
          6;
    }
  }
  return v;
}

P3 reflect(P3 p, MirrorAxis axis, double c) => switch (axis) {
  MirrorAxis.x => (2 * c - p.$1, p.$2, p.$3),
  MirrorAxis.y => (p.$1, 2 * c - p.$2, p.$3),
  MirrorAxis.z => (p.$1, p.$2, 2 * c - p.$3),
};

double planeCenter(Document d, Set<String> ids, MirrorAxis axis) {
  final b = NodeBounds.ofAll([
    for (final n in d.roots)
      if (ids.contains(n.id)) n,
  ])!;
  return switch (axis) {
    MirrorAxis.x => b.centerX,
    MirrorAxis.y => b.centerY,
    MirrorAxis.z => (b.minZ + b.maxZ) / 2,
  };
}

/// A closed mesh that is NOT symmetric about x = 0: a cube with one top corner pulled in.
Future<MeshData> lopsided() async {
  final c = await FakeGeometryEngine().primitive(ShapeKind.box, width: 10, depth: 10, height: 10);
  final p = Float32List.fromList(c.positions);
  // vertex 6 is (+x, +y, +z): drag it toward the middle
  p[6 * 3] -= 4;
  p[6 * 3 + 1] -= 3;
  return MeshData(p, c.indices);
}

Placement randomPlacement(math.Random r) {
  double u(double lo, double hi) => lo + r.nextDouble() * (hi - lo);
  return Placement(x: u(-40, 40), y: u(-40, 40), z: u(0, 20), rx: u(-180, 180), ry: u(-80, 80), rz: u(-180, 180));
}

void main() {
  test('reflection() fixes its plane and swaps the two sides', () {
    final m = Mirror.reflection(MirrorAxis.x, 5);
    final a = m.transformPoint(7, 2, 3), b = m.transformPoint(5, 2, 3);
    expect([a.x, a.y, a.z], [3, 2, 3]);
    expect([b.x, b.y, b.z], [5, 2, 3]);
    final z = Mirror.reflection(MirrorAxis.z, 10).transformPoint(1, 1, 4);
    expect(z.z, 16);
  });

  group('world-space equivalence: mirrored vertices are exactly the reflected originals', () {
    for (final axis in MirrorAxis.values) {
      test('symmetric shapes, random placements, axis ${axis.name}', () async {
        final rnd = math.Random(axis.index + 1);
        for (var i = 0; i < 60; i++) {
          final n = ShapeNode(
            id: 'a',
            name: 'a',
            kind: ShapeKind.values[i % 4],
            width: 5 + rnd.nextDouble() * 20,
            depth: 5 + rnd.nextDouble() * 20,
            height: 5 + rnd.nextDouble() * 20,
            placement: randomPlacement(rnd),
          );
          final d = Document(roots: [n]);
          final c = planeCenter(d, {'a'}, axis);
          final out = Mirror.apply(d, {'a'}, axis: axis, plane: MirrorPlane.center, copy: false, nextId: counter()).document;
          expect(
            samePoints(await worldVerts(out), [for (final p in await worldVerts(d)) reflect(p, axis, c)]),
            isTrue,
            reason: 'iteration $i',
          );
        }
      });

      test('an imported mesh (asymmetric) is flipped, stays right-side-out, axis ${axis.name}', () async {
        final rnd = math.Random(10 + axis.index);
        final mesh = MeshTools.restOnWorkplane(await lopsided());
        final base = MeshNode.fromMesh(id: 'a', name: 'a', mesh: mesh).resized(width: 14, depth: 9, height: 20);
        for (var i = 0; i < 25; i++) {
          final d = Document(roots: [base.withPlacement(randomPlacement(rnd))]);
          final c = planeCenter(d, {'a'}, axis);
          final out = Mirror.apply(d, {'a'}, axis: axis, plane: MirrorPlane.center, copy: false, nextId: counter()).document;
          expect(
            samePoints(await worldVerts(out), [for (final p in await worldVerts(d)) reflect(p, axis, c)]),
            isTrue,
            reason: 'iteration $i',
          );
          final v0 = await signedVolume(d), v1 = await signedVolume(out);
          expect(v0 > 0, isTrue);
          expect(v1, closeTo(v0, v0 * 1e-4), reason: 'volume must stay positive and equal, or the mesh is inside out');
        }
      });
    }

    test('an imported outline: every point is the reflection of an original point, ring winding is kept', () {
      const tri = Outline([0, 0, 20, 0, 5, 12]); // asymmetric triangle
      final n = OutlineNode(
        id: 'a',
        name: 'a',
        height: 4,
        shapes: const [
          ShapeOutlines([tri]),
        ],
        placement: const Placement(x: 7, y: 3, rz: 33),
      );
      final d = Document(roots: [n]);
      final c = planeCenter(d, {'a'}, MirrorAxis.x);
      final out = Mirror.apply(d, {'a'}, axis: MirrorAxis.x, plane: MirrorPlane.center, copy: false, nextId: counter()).document;
      List<P3> pts(Document x) {
        final o = Footprint.of(x).single.outlines.single.points;
        return [for (var i = 0; i < o.length; i += 2) (o[i], o[i + 1], 0.0)];
      }

      expect(samePoints(pts(out), [for (final p in pts(d)) reflect(p, MirrorAxis.x, c)]), isTrue);
      double area(Document x) {
        final o = Footprint.of(x).single.outlines.single.points;
        var a = 0.0;
        for (var i = 0; i < o.length; i += 2) {
          final j = (i + 2) % o.length;
          a += o[i] * o[j + 1] - o[j] * o[i + 1];
        }
        return a / 2;
      }

      expect(area(out).sign, area(d).sign, reason: 'a mirrored ring must keep its winding direction');
      expect(area(out).abs(), closeTo(area(d).abs(), 1e-9));
    });

    test('groups: a nested, rotated tree of mixed nodes mirrors as a whole', () async {
      final mesh = MeshTools.restOnWorkplane(await lopsided());
      GroupNode tree() => GroupNode(
        id: 'g',
        name: 'g',
        op: GroupOp.bundle,
        placement: const Placement(x: 20, y: -10, rz: 25, ry: 10),
        children: [
          ShapeNode(
            id: 's',
            name: 's',
            kind: ShapeKind.box,
            width: 8,
            depth: 4,
            height: 6,
            placement: const Placement(x: 5, y: 2, z: 1, rz: 40),
          ),
          MeshNode.fromMesh(id: 'm', name: 'm', mesh: mesh, placement: const Placement(x: -6, y: 3, rx: 15)),
          GroupNode(
            id: 'g2',
            name: 'g2',
            op: GroupOp.bundle,
            placement: const Placement(x: 3, rz: -50),
            children: [MeshNode.fromMesh(id: 'm2', name: 'm2', mesh: mesh, placement: const Placement(x: 2, y: 2, ry: 20))],
          ),
        ],
      );
      final d = Document(roots: [tree()]);
      for (final axis in MirrorAxis.values) {
        final c = planeCenter(d, {'g'}, axis);
        final out = Mirror.apply(d, {'g'}, axis: axis, plane: MirrorPlane.center, copy: false, nextId: counter()).document;
        expect(samePoints(await worldVerts(out), [for (final p in await worldVerts(d)) reflect(p, axis, c)]), isTrue, reason: axis.name);
        expect(
          await signedVolume(out),
          closeTo(await signedVolume(d), 1e-3),
          reason: '${axis.name}: no mesh inside a group may turn inside out',
        );
      }
    });

    test('mirroring twice about the same plane gives back the original geometry', () async {
      final mesh = MeshTools.restOnWorkplane(await lopsided());
      final d = Document(
        roots: [
          ShapeNode(
            id: 'a',
            name: 'a',
            kind: ShapeKind.cone,
            width: 9,
            depth: 9,
            height: 12,
            placement: const Placement(x: 3, y: 4, rx: 30, rz: 70),
          ),
          MeshNode.fromMesh(id: 'b', name: 'b', mesh: mesh, placement: const Placement(x: -20, ry: 25)),
        ],
      );
      final before = await worldVerts(d);
      var x = d;
      for (var i = 0; i < 2; i++) {
        // same absolute plane both times
        x = Mirror.apply(x, {'a', 'b'}, axis: MirrorAxis.y, plane: MirrorPlane.origin, copy: false, nextId: counter()).document;
      }
      expect(samePoints(await worldVerts(x), before), isTrue);
    });
  });

  group('copies, in place, locked, planes', () {
    ShapeNode box(String id, {double x = 0, double y = 0, bool locked = false}) => ShapeNode(
      id: id,
      name: id,
      kind: ShapeKind.box,
      width: 10,
      depth: 6,
      height: 4,
      placement: Placement(x: x, y: y),
      locked: locked,
    );

    test('a mirror copy at the positive plane sits right next to the original and the original is untouched', () {
      final d = Document(roots: [box('a', x: 100)]);
      final r = Mirror.apply(d, {'a'}, axis: MirrorAxis.x, plane: MirrorPlane.positive, copy: true, nextId: counter());
      expect(r.newIds, hasLength(1));
      expect(r.document.find('a')!.placement.x, 100);
      final copy = NodeBounds.of(r.document.find(r.newIds.single)!)!, orig = NodeBounds.of(d.find('a')!)!;
      expect(copy.minX, closeTo(orig.maxX, 1e-9), reason: 'adjacent, not overlapping');
      expect(copy.width, closeTo(orig.width, 1e-9));
    });

    test('negative plane puts the copy on the low side; origin plane reflects through the world origin', () {
      final d = Document(roots: [box('a', x: 30, y: 8)]);
      final lo = Mirror.apply(d, {'a'}, axis: MirrorAxis.y, plane: MirrorPlane.negative, copy: true, nextId: counter());
      expect(NodeBounds.of(lo.document.find(lo.newIds.single)!)!.maxY, closeTo(NodeBounds.of(d.find('a')!)!.minY, 1e-9));
      final og = Mirror.apply(d, {'a'}, axis: MirrorAxis.x, plane: MirrorPlane.origin, copy: false, nextId: counter());
      expect(og.document.find('a')!.placement.x, closeTo(-30, 1e-9));
    });

    test('copies get fresh ids throughout a group and keep their laser layer', () {
      var d = Document(
        roots: [
          GroupNode(id: 'g', name: 'g', children: [box('k1'), box('k2', x: 20)]),
        ],
      );
      d = d.copyWith(laser: d.laser.copyWith(layerOf: {'g': 2}));
      final r = Mirror.apply(d, {'g'}, axis: MirrorAxis.x, plane: MirrorPlane.positive, copy: true, nextId: counter());
      final ids = r.document.allNodes.map((n) => n.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'no id collisions');
      expect(r.document.laser.layerOf[r.newIds.single], 2);
    });

    test('in place: ids and order are kept; locked nodes are skipped; nothing new is created', () {
      final d = Document(roots: [box('a', x: 5), box('l', x: 50, locked: true), box('b', x: 90)]);
      final r = Mirror.apply(d, {'a', 'l', 'b'}, axis: MirrorAxis.x, plane: MirrorPlane.origin, copy: false, nextId: counter());
      expect(r.newIds, isEmpty);
      expect(r.document.roots.map((n) => n.id), ['a', 'l', 'b']);
      expect(r.document.find('l')!.placement.x, 50, reason: 'locked');
      expect(r.document.find('a')!.placement.x, closeTo(-5, 1e-9));
      expect(r.document.find('b')!.placement.x, closeTo(-90, 1e-9));
    });

    test('a node that sits on the mirror plane (centre) flipped in place does not move', () {
      final d = Document(roots: [box('a', x: 12, y: -3)]);
      final r = Mirror.apply(d, {'a'}, axis: MirrorAxis.x, plane: MirrorPlane.center, copy: false, nextId: counter());
      expect([r.document.find('a')!.placement.x, r.document.find('a')!.placement.y], [12, -3]);
    });

    test('no selection, nested ids, or an unknown id change nothing', () {
      final d = Document(
        roots: [
          GroupNode(id: 'g', name: 'g', children: [box('k')]),
        ],
      );
      for (final ids in [
        <String>{},
        {'k'},
        {'nope'},
      ]) {
        final r = Mirror.apply(d, ids, axis: MirrorAxis.x, plane: MirrorPlane.center, copy: true, nextId: counter());
        expect(r.newIds, isEmpty);
        expect(identical(r.document, d), isTrue);
      }
    });
  });

  test('MeshTools.flipX negates x, reverses winding, and keeps the volume', () async {
    final m = await lopsided();
    final f = MeshTools.flipX(m);
    expect(f.positions[0], -m.positions[0]);
    expect(f.indices[1], m.indices[2]);
    expect(f.indices[2], m.indices[1]);
    double vol(MeshData x) {
      var v = 0.0;
      for (var k = 0; k + 2 < x.indices.length; k += 3) {
        final a = x.indices[k] * 3, b = x.indices[k + 1] * 3, c = x.indices[k + 2] * 3;
        final p = x.positions;
        v +=
            (p[a] * (p[b + 1] * p[c + 2] - p[b + 2] * p[c + 1]) -
                p[a + 1] * (p[b] * p[c + 2] - p[b + 2] * p[c]) +
                p[a + 2] * (p[b] * p[c + 1] - p[b + 1] * p[c])) /
            6;
      }
      return v;
    }

    expect(vol(f), closeTo(vol(m), 1e-4));
    expect(vol(m) > 0, isTrue);
    expect(identical(f.positions, m.positions), isFalse, reason: 'the input is not modified');
    expect(m.positions[0] != f.positions[0] || m.positions[0] == 0, isTrue);
    expect(Mat4.identity.m.length, 16);
  });
}
