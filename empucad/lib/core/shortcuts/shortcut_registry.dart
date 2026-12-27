/// Every keyboard shortcut in the app, defined once. The key bindings and the help dialog are both generated
/// from this list, so a shortcut cannot exist without being documented (and a documented one cannot be missing).
/// Plain data, so it is testable without Flutter; `presentation/shortcuts` turns it into real key bindings.

enum ShortcutAction {
  open,
  save,
  undo,
  redo,
  duplicate,
  delete,
  group,
  ungroup,
  selectAll,
  deselect,
  nudgeLeft,
  nudgeRight,
  nudgeBack,
  nudgeForward,
  nudgeDown,
  nudgeUp,
  frameAll,
  help,
}

enum ShortcutGroup {
  file('File'),
  edit('Edit'),
  selection('Selection'),
  move('Move the selection'),
  view('View and help');

  const ShortcutGroup(this.title);
  final String title;
}

/// One key plus modifiers. [primary] is Ctrl on Windows and Linux and Cmd on macOS.
final class KeyChord {
  const KeyChord(this.key, {this.primary = false, this.shift = false, this.alt = false});

  /// A name from [Shortcuts.knownKeys].
  final String key;
  final bool primary, shift, alt;

  /// How to show it: "Ctrl+Shift+Z", or "⌘⇧Z" on Apple platforms.
  String describe({bool apple = false}) {
    final k = _keyLabel(key);
    if (apple) return '${alt ? '⌥' : ''}${shift ? '⇧' : ''}${primary ? '⌘' : ''}$k';
    return [if (primary) 'Ctrl', if (alt) 'Alt', if (shift) 'Shift', k].join('+');
  }

  static String _keyLabel(String key) => switch (key) {
        'Delete' => 'Del',
        'Escape' => 'Esc',
        'ArrowLeft' => '←',
        'ArrowRight' => '→',
        'ArrowUp' => '↑',
        'ArrowDown' => '↓',
        'PageUp' => 'PgUp',
        'PageDown' => 'PgDn',
        _ => key,
      };

  String get signature => '${primary ? 'P' : ''}${shift ? 'S' : ''}${alt ? 'A' : ''}:$key';
}

final class ShortcutDef {
  const ShortcutDef(this.action, this.label, this.group, this.chords, {this.shiftMultiplies = false});
  final ShortcutAction action;
  final String label;
  final ShortcutGroup group;
  final List<KeyChord> chords;

  /// Holding Shift with the listed chord does the same thing ten times over (used by the nudge keys).
  final bool shiftMultiplies;
}

/// A mouse or touch gesture, listed in the help dialog beside the keys.
final class GestureHelp {
  const GestureHelp(this.what, this.how);
  final String what, how;
}

abstract final class Shortcuts {
  /// Key names the registry may use. The Flutter layer must map every one of these to a real key.
  static const knownKeys = <String>{
    'A', 'D', 'F', 'G', 'O', 'S', 'Z', //
    'Delete', 'Escape', 'F1', //
    'ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', 'PageUp', 'PageDown',
  };

  static const all = <ShortcutDef>[
    ShortcutDef(ShortcutAction.open, 'Open a design', ShortcutGroup.file, [KeyChord('O', primary: true)]),
    ShortcutDef(ShortcutAction.save, 'Save the design', ShortcutGroup.file, [KeyChord('S', primary: true)]),
    ShortcutDef(ShortcutAction.undo, 'Undo', ShortcutGroup.edit, [KeyChord('Z', primary: true)]),
    ShortcutDef(ShortcutAction.redo, 'Redo', ShortcutGroup.edit, [KeyChord('Z', primary: true, shift: true)]),
    ShortcutDef(ShortcutAction.duplicate, 'Duplicate', ShortcutGroup.edit, [KeyChord('D', primary: true)]),
    ShortcutDef(ShortcutAction.delete, 'Delete', ShortcutGroup.edit, [KeyChord('Delete')]),
    ShortcutDef(ShortcutAction.group, 'Group the selection', ShortcutGroup.edit, [KeyChord('G', primary: true)]),
    ShortcutDef(ShortcutAction.ungroup, 'Ungroup', ShortcutGroup.edit, [KeyChord('G', primary: true, shift: true)]),
    ShortcutDef(ShortcutAction.selectAll, 'Select everything visible', ShortcutGroup.selection, [KeyChord('A', primary: true)]),
    ShortcutDef(ShortcutAction.deselect, 'Clear the selection', ShortcutGroup.selection, [KeyChord('Escape')]),
    ShortcutDef(ShortcutAction.nudgeLeft, 'Move left', ShortcutGroup.move, [KeyChord('ArrowLeft')], shiftMultiplies: true),
    ShortcutDef(ShortcutAction.nudgeRight, 'Move right', ShortcutGroup.move, [KeyChord('ArrowRight')], shiftMultiplies: true),
    ShortcutDef(ShortcutAction.nudgeBack, 'Move back', ShortcutGroup.move, [KeyChord('ArrowUp')], shiftMultiplies: true),
    ShortcutDef(ShortcutAction.nudgeForward, 'Move forward', ShortcutGroup.move, [KeyChord('ArrowDown')], shiftMultiplies: true),
    ShortcutDef(ShortcutAction.nudgeUp, 'Move up', ShortcutGroup.move, [KeyChord('PageUp')], shiftMultiplies: true),
    ShortcutDef(ShortcutAction.nudgeDown, 'Move down', ShortcutGroup.move, [KeyChord('PageDown')], shiftMultiplies: true),
    ShortcutDef(ShortcutAction.frameAll, 'Frame everything in view', ShortcutGroup.view, [KeyChord('F')]),
    ShortcutDef(ShortcutAction.help, 'Show this list', ShortcutGroup.view, [KeyChord('F1')]),
  ];

  static const gestures = <GestureHelp>[
    GestureHelp('Orbit the view', 'Drag (or one finger)'),
    GestureHelp('Zoom', 'Scroll wheel or pinch'),
    GestureHelp('Pan the view', 'Two fingers, or Pan mode then drag'),
    GestureHelp('Select a shape', 'Click it'),
    GestureHelp('Add to the selection', 'Shift or Ctrl + click'),
    GestureHelp('Rename an object', 'Double-click it in the Objects list'),
  ];

  static ShortcutDef of(ShortcutAction a) => all.firstWhere((d) => d.action == a);

  /// Definitions grouped in display order; groups with nothing in them are left out.
  static List<(ShortcutGroup, List<ShortcutDef>)> byGroup() => [
        for (final g in ShortcutGroup.values)
          if (all.any((d) => d.group == g)) (g, [for (final d in all) if (d.group == g) d]),
      ];
}
