import 'package:empucad/application/arrange.dart';
import 'package:empucad/application/footprint.dart';
import 'package:empucad/application/mirror.dart';
import 'package:empucad/application/outliner.dart';
import 'package:empucad/application/text_nodes.dart';
import 'package:empucad/data/codec/document_codec.dart';
import 'package:empucad/domain/entities/document.dart';
import 'package:empucad/domain/entities/placement.dart';
import 'package:empucad/domain/entities/scene_node.dart';
import 'package:empucad/domain/entities/text_spec.dart';
import 'package:empucad/domain/ports/geometry_engine.dart';
import 'package:test/test.dart';

import 'support/fake_text_shaper.dart';

Future<String?> failure(Future<Object?> Function() f) async {
  try {
    await f();
  } on InvalidInputFailure catch (e) {
    return e.message;
  }
  return null;
}

void main() {
  late FakeTextShaper shaper;
  late TextNodes nodes;
  setUp(() {
    shaper = FakeTextShaper();
    nodes = TextNodes(shaper);
  });

  group('TextSpec', () {
    test('validation names the problem', () {
      expect(const TextSpec(text: 'Hi').validate(), isNull);
      expect(const TextSpec(text: '   ').validate(), contains('Type some text'));
      expect(const TextSpec(text: 'x', sizeMm: 0).validate(), contains('height'));
      expect(const TextSpec(text: 'x', sizeMm: 5000).validate(), contains('height'));
      expect(const TextSpec(text: 'x', sizeMm: double.nan).validate(), contains('height'));
      expect(const TextSpec(text: 'x', lineSpacing: 0.1).validate(), contains('Line spacing'));
      expect(const TextSpec(text: 'x', sizeMm: 10, letterSpacingMm: 99).validate(), contains('Letter spacing'));
      expect(TextSpec(text: 'x' * 2001).validate(), contains('too long'));
    });

    test('the label is the first non-empty line, trimmed and shortened', () {
      expect(const TextSpec(text: '\n  Hello  \nworld').label, 'Hello');
      expect(TextSpec(text: 'A' * 40).label, '${'A' * 24}…');
      expect(const TextSpec(text: '  ').label, 'Text');
    });

    test('equality covers every field', () {
      const a = TextSpec(text: 'x');
      expect(a == const TextSpec(text: 'x'), isTrue);
      for (final b in [
        a.copyWith(text: 'y'),
        a.copyWith(sizeMm: 11),
        a.copyWith(letterSpacingMm: 1),
        a.copyWith(lineSpacing: 2),
        a.copyWith(align: TextAlign.right),
      ]) {
        expect(a == b, isFalse);
      }
    });
  });

  group('creating text', () {
    test('makes an outline node that remembers its text, is named after it, and has the thickness asked', () async {
      final r = await nodes.create(const TextSpec(text: 'Hello', sizeMm: 8), id: 't1', thickness: 3);
      expect(r.node.name, 'Hello');
      expect(r.node.text!.text, 'Hello');
      expect(r.node.height, 3);
      expect(r.node.shapes, hasLength(5));
      expect(r.warnings, isEmpty);
      expect(shaper.calls.single.sizeMm, 8);
    });

    test('bad input never reaches the shaper', () async {
      expect(await failure(() => nodes.create(const TextSpec(text: ''), id: 't')), contains('Type some text'));
      expect(await failure(() => nodes.create(const TextSpec(text: 'x'), id: 't', thickness: 0)), contains('Thickness'));
      expect(shaper.calls, isEmpty);
    });

    test('characters the font lacks are reported, and an all-missing text fails clearly', () async {
      shaper.lacking = 'é';
      final r = await nodes.create(const TextSpec(text: 'café'), id: 't');
      expect(r.warnings.single, contains('"é"'));
      expect(r.node.shapes, hasLength(3));
      expect(await failure(() => nodes.create(const TextSpec(text: 'éé'), id: 't')), contains('no visible'));
    });
  });

  group('editing text', () {
    OutlineNode made() => OutlineNode(
      id: 't1',
      name: 'Hello',
      text: const TextSpec(text: 'Hello'),
      shapes: const [],
      height: 4,
      placement: const Placement(x: 30, y: 12, z: 2, rz: 15),
      color: 0xFF112233,
      isHole: true,
      hidden: true,
      locked: true,
    );

    test('redraws the outlines and keeps position, thickness, colour and every flag', () async {
      final r = await nodes.update(made(), const TextSpec(text: 'Bye', sizeMm: 20));
      final n = r.node;
      expect(n.shapes, hasLength(3));
      expect(n.text!.text, 'Bye');
      expect([n.id, n.height, n.color, n.isHole, n.hidden, n.locked], ['t1', 4, 0xFF112233, true, true, true]);
      expect([n.placement.x, n.placement.y, n.placement.z, n.placement.rz], [30, 12, 2, 15]);
    });

    test('the name follows the text only while it is still the automatic one', () async {
      expect((await nodes.update(made(), const TextSpec(text: 'Bye'))).node.name, 'Bye');
      final renamed = made().copyWith(name: 'Lid label');
      expect(
        (await nodes.update(renamed, const TextSpec(text: 'Bye'))).node.name,
        'Lid label',
        reason: 'a name the user chose is never overwritten',
      );
    });

    test('a node that was not made from text cannot be edited as text, and bad text is refused', () async {
      final plain = OutlineNode(id: 'o', name: 'o', shapes: const [], height: 1);
      expect(await failure(() => nodes.update(plain, const TextSpec(text: 'x'))), contains('not made from text'));
      expect(await failure(() => nodes.update(made(), const TextSpec(text: ''))), contains('Type some text'));
    });
  });

  group('text is an ordinary outline node everywhere else', () {
    test('it saves and reopens with every setting', () async {
      final r = await nodes.create(
        const TextSpec(text: 'Line1\nLine2', sizeMm: 7.5, letterSpacingMm: 0.4, lineSpacing: 1.3, align: TextAlign.center),
        id: 't1',
      );
      final back = DocumentCodec.decode(DocumentCodec.encode(Document(roots: [r.node]))).roots.single as OutlineNode;
      expect(back.text, r.node.text);
      expect(back.shapes.length, r.node.shapes.length);
    });

    test('a plain outline writes no text key; corrupt text settings reject the file', () {
      final text = DocumentCodec.encode(
        Document(
          roots: [OutlineNode(id: 'o', name: 'o', shapes: const [], height: 1)],
        ),
      );
      expect(text.contains('"text"'), isFalse);
      String doc(String t) =>
          '{"app":"EmpuCAD","version":1,"nodes":[{"type":"outline","id":"o","height":1,"shapes":[],"at":[0,0,0],"rot":[0,0,0],"text":$t}]}';
      expect(DocumentCodec.decode(doc('{"text":"ok"}')).roots, hasLength(1));
      for (final bad in ['"x"', '{}', '{"text":"a","size":0}', '{"text":"a","size":"big"}', '{"text":"   "}', '{"text":"a","lines":99}']) {
        expect(() => DocumentCodec.decode(doc(bad)), throwsA(isA<FormatException>()), reason: bad);
      }
    });

    test('the object list calls it Text; machining and burning see its outlines; duplicating keeps it editable', () async {
      final n = (await nodes.create(const TextSpec(text: 'AB'), id: 't1')).node;
      final d = Document(roots: [n]);
      expect(Outliner.kindLabel(n), 'Text');
      expect(Footprint.of(d).single.outlines, hasLength(2));
      var i = 0;
      final copy = Arrange.duplicate(d, {'t1'}, nextId: () => 'c${++i}');
      expect((copy.document.find(copy.newIds.single) as OutlineNode).text!.text, 'AB');
    });

    test('mirrored text is flipped for real, so it becomes plain outlines rather than lying about its settings', () async {
      final n = (await nodes.create(const TextSpec(text: 'AB'), id: 't1')).node;
      final r = Mirror.apply(
        Document(roots: [n]),
        {'t1'},
        axis: MirrorAxis.x,
        plane: MirrorPlane.center,
        copy: false,
        nextId: () => 'x',
      );
      final m = r.document.find('t1') as OutlineNode;
      expect(m.text, isNull);
      expect(m.shapes, hasLength(2));
      expect(Outliner.kindLabel(m), 'Imported outline');
    });
  });
}
