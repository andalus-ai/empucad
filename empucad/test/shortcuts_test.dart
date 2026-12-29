import 'package:empucad/application/selection_rules.dart';
import 'package:empucad/core/shortcuts/shortcut_registry.dart';
import 'package:empucad/domain/entities/document.dart';
import 'package:empucad/domain/entities/scene_node.dart';
import 'package:test/test.dart';

ShapeNode box(String id, {bool hidden = false, bool locked = false}) =>
    ShapeNode(id: id, name: id, kind: ShapeKind.box, width: 1, depth: 1, height: 1, hidden: hidden, locked: locked);

void main() {
  group('registry', () {
    test('every action is defined exactly once, with a label and at least one key', () {
      for (final a in ShortcutAction.values) {
        final defs = Shortcuts.all.where((d) => d.action == a).toList();
        expect(defs, hasLength(1), reason: 'action ${a.name}');
        expect(defs.single.label.trim().isEmpty, isFalse);
        expect(defs.single.chords.isNotEmpty, isTrue);
      }
      expect(Shortcuts.all, hasLength(ShortcutAction.values.length));
    });

    test('no two actions share a key combination, also counting the Shift-for-x10 variants', () {
      final seen = <String, ShortcutAction>{};
      for (final d in Shortcuts.all) {
        for (final c in d.chords) {
          for (final sig in [c.signature, if (d.shiftMultiplies) KeyChord(c.key, primary: c.primary, shift: true, alt: c.alt).signature]) {
            expect(seen.containsKey(sig), isFalse, reason: '$sig is used by both ${seen[sig]?.name} and ${d.action.name}');
            seen[sig] = d.action;
          }
        }
      }
    });

    test('only known key names are used, and shift-multiplied keys are never already shifted', () {
      for (final d in Shortcuts.all) {
        for (final c in d.chords) {
          expect(Shortcuts.knownKeys.contains(c.key), isTrue, reason: c.key);
          if (d.shiftMultiplies) expect(c.shift, isFalse, reason: '${d.action.name} would collide with its own Shift variant');
        }
      }
    });

    test('groups come out in display order, none empty, and together they hold every shortcut', () {
      final groups = Shortcuts.byGroup();
      expect(groups.map((g) => g.$1), ShortcutGroup.values.where((g) => Shortcuts.all.any((d) => d.group == g)));
      expect(groups.every((g) => g.$2.isNotEmpty), isTrue);
      expect(groups.fold<int>(0, (n, g) => n + g.$2.length), Shortcuts.all.length);
      expect(groups.first.$1.title, 'File');
    });

    test('the keys people expect are where they expect them', () {
      String key(ShortcutAction a) => Shortcuts.of(a).chords.first.describe();
      expect(key(ShortcutAction.undo), 'Ctrl+Z');
      expect(key(ShortcutAction.redo), 'Ctrl+Shift+Z');
      expect(key(ShortcutAction.duplicate), 'Ctrl+D');
      expect(key(ShortcutAction.save), 'Ctrl+S');
      expect(key(ShortcutAction.selectAll), 'Ctrl+A');
      expect(key(ShortcutAction.delete), 'Del');
      expect(key(ShortcutAction.deselect), 'Esc');
    });
  });

  group('describing keys', () {
    test('Windows/Linux spell out modifiers in a fixed order; Apple uses symbols', () {
      const c = KeyChord('Z', primary: true, shift: true, alt: true);
      expect(c.describe(), 'Ctrl+Alt+Shift+Z');
      expect(c.describe(apple: true), '⌥⇧⌘Z');
      expect(const KeyChord('ArrowLeft').describe(), '←');
      expect(const KeyChord('PageDown').describe(apple: true), 'PgDn');
      expect(const KeyChord('F1').describe(), 'F1');
    });

    test('signatures tell different modifier combinations apart', () {
      expect(const KeyChord('G', primary: true).signature == const KeyChord('G', primary: true, shift: true).signature, isFalse);
      expect(const KeyChord('G').signature == const KeyChord('G').signature, isTrue);
    });
  });

  test('gestures are listed with plain wording', () {
    expect(Shortcuts.gestures.isNotEmpty, isTrue);
    expect(Shortcuts.gestures.every((g) => g.what.isNotEmpty && g.how.isNotEmpty), isTrue);
  });

  group('select all', () {
    test('takes every visible top-level node, locked ones included, hidden ones left out, nested ones not listed', () {
      final d = Document(roots: [
        box('a'),
        box('h', hidden: true),
        box('l', locked: true),
        GroupNode(id: 'g', name: 'g', children: [box('inner')]),
      ]);
      expect(SelectionRules.selectAll(d), {'a', 'l', 'g'});
    });

    test('an empty design selects nothing', () {
      expect(SelectionRules.selectAll(const Document()), isEmpty);
    });
  });
}
