import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart' hide Viewport;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/arrange.dart';
import '../../application/mirror.dart';
import '../../core/design/tokens.dart';
import '../../application/open_document.dart';
import '../../data/codec/document_codec.dart';
import '../../domain/entities/scene_node.dart';
import '../../domain/ports/geometry_engine.dart';
import '../state/editor_notifier.dart';
import '../state/engine_providers.dart';
import '../state/export_service.dart';
import '../state/scene_providers.dart';
import '../state/selection_notifier.dart';
import '../state/theme_notifier.dart';
import '../state/ui_state.dart';
import '../state/workspace_notifier.dart';
import '../viewport/viewport.dart';
import '../design/app_menu_button.dart';
import '../widgets/array_dialog.dart';
import '../widgets/cam_panel.dart';
import '../widgets/inspector_panel.dart';
import '../widgets/outliner_panel.dart';
import '../widgets/workspace_status_bar.dart';
import '../widgets/laser_panel.dart';
import '../widgets/shape_palette.dart';
import '../widgets/tool_button.dart';

class EditorScreen extends ConsumerWidget {
  const EditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.watch(editorProvider);
    final sel = ref.watch(selectionProvider);
    final doc = editor.document;
    final ed = ref.read(editorProvider.notifier);
    final panMode = ref.watch(panModeProvider);
    // watched here, not inside the LayoutBuilder callback: Riverpod only allows watch during build
    final workspace = ref.watch(workspaceProvider);
    final snapNow = ref.watch(snapProvider);

    void snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

    Future<void> guarded(Future<void> Function() body) async {
      try {
        await body();
      } on FormatException catch (e) {
        snack(e.message);
      } on EngineFailure catch (e) {
        snack(e.message);
      } catch (e) {
        snack('$e');
      }
    }

    final selectedGroup = sel.length == 1 && doc.find(sel.single) is GroupNode ? sel.single : null;

    // ---- actions: each is used by the wide toolbar AND the compact overflow menu
    Future<void> openFile() => guarded(() async {
      final text = await ref.read(importServiceProvider).pickText(extensions: const ['empucad', 'dabble']);
      if (text == null) return;
      final opened = DocumentOpener.open(text);
      ed.load(opened.document);
      if (opened.warnings.isNotEmpty && context.mounted) await _showImportNotes(context, opened.warnings);
    });
    Future<void> saveFile() => guarded(() async {
      await ref
          .read(exportServiceProvider)
          .save(
            suggestedName: '${doc.name}.empucad',
            extension: 'empucad',
            bytes: Uint8List.fromList(utf8.encode(DocumentCodec.encode(doc))),
          );
    });
    Future<void> importSvg() => guarded(() async {
      final text = await ref.read(importServiceProvider).pickText(extensions: const ['svg']);
      if (text == null) return;
      final node = await ref.read(importSvgProvider)(text, id: ed.nextId(), name: 'SVG');
      ed.addNode(node);
      ref.read(selectionProvider.notifier).select(node.id);
      ref.read(cameraProvider.notifier).frameScene(ref.read(sceneProvider).value);
    });
    Future<void> importStl() => guarded(() async {
      final bytes = await ref.read(importServiceProvider).pickBytes(extensions: const ['stl']);
      if (bytes == null) return;
      final r = await ref.read(importStlProvider)(bytes, id: ed.nextId());
      ed.addNode(r.node);
      ref.read(selectionProvider.notifier).select(r.node.id);
      ref.read(cameraProvider.notifier).frameScene(ref.read(sceneProvider).value);
      if (r.warnings.isNotEmpty && context.mounted) await _showImportNotes(context, r.warnings, title: 'Check this mesh');
    });
    Future<void> exportStl() => guarded(() async {
      final bytes = await ref.read(exportStlProvider)(doc);
      if (bytes == null) return snack('Nothing solid to export.');
      await ref.read(exportServiceProvider).save(suggestedName: '${doc.name}.stl', extension: 'stl', bytes: bytes);
    });
    void duplicate() => ref.read(selectionProvider.notifier).setAll(ed.duplicate(sel));
    void groupSelection() {
      final id = ed.group(sel);
      if (id != null) ref.read(selectionProvider.notifier).select(id);
    }

    void frameAll() => ref.read(cameraProvider.notifier).frameScene(ref.read(sceneProvider).value);
    final darkTheme = ref.watch(themeModeProvider) == ThemeMode.dark;
    void toggleTheme() => ref.read(themeModeProvider.notifier).toggle();

    final fileMenu = AppMenuButton(
      icon: Icons.folder_open,
      label: 'File',
      tooltip: 'File: open, save, import and export',
      entries: [
        AppMenuEntry(label: 'Open…', icon: Icons.folder_open_outlined, hint: 'EmpuCAD or DabbleCAD', onSelected: openFile),
        AppMenuEntry(label: 'Save…', icon: Icons.save_outlined, onSelected: saveFile),
        AppMenuEntry(label: 'Import SVG…', icon: Icons.draw_outlined, dividerBefore: true, onSelected: importSvg),
        AppMenuEntry(label: 'Import STL…', icon: Icons.deployed_code_outlined, onSelected: importStl),
        AppMenuEntry(
          label: 'Export STL…',
          icon: Icons.view_in_ar,
          enabled: doc.roots.isNotEmpty,
          dividerBefore: true,
          onSelected: exportStl,
        ),
      ],
    );
    final alignMenu = AppMenuButton(
      icon: Icons.align_horizontal_left,
      tooltip: 'Align the selection',
      entries: [
        for (final (mode, label, divider) in const [
          (AlignMode.left, 'Left edges', false),
          (AlignMode.centerX, 'Centres, left to right', false),
          (AlignMode.right, 'Right edges', false),
          (AlignMode.front, 'Front edges', true),
          (AlignMode.centerY, 'Centres, front to back', false),
          (AlignMode.back, 'Back edges', false),
          (AlignMode.base, 'Bottoms', true),
          (AlignMode.top, 'Tops', false),
        ])
          AppMenuEntry(label: label, enabled: sel.length >= 2, dividerBefore: divider, onSelected: () => ed.align(sel, mode)),
      ],
    );
    // flipping keeps the selection; mirror copies add the copies to it
    void flip(MirrorAxis axis) => ed.mirror(sel, axis: axis, plane: MirrorPlane.center, copy: false);
    void mirrorCopy(MirrorAxis axis, MirrorPlane plane) {
      final made = ed.mirror(sel, axis: axis, plane: plane, copy: true);
      ref.read(selectionProvider.notifier).setAll([...sel, ...made]);
    }

    final mirrorEntries = [
      AppMenuEntry(label: 'Flip left ↔ right', icon: Icons.flip, enabled: sel.isNotEmpty, onSelected: () => flip(MirrorAxis.x)),
      AppMenuEntry(label: 'Flip front ↔ back', icon: Icons.flip, enabled: sel.isNotEmpty, onSelected: () => flip(MirrorAxis.y)),
      AppMenuEntry(label: 'Flip upside down', icon: Icons.flip, enabled: sel.isNotEmpty, onSelected: () => flip(MirrorAxis.z)),
      AppMenuEntry(
        label: 'Mirror copy to the right',
        icon: Icons.flip_to_back,
        enabled: sel.isNotEmpty,
        dividerBefore: true,
        onSelected: () => mirrorCopy(MirrorAxis.x, MirrorPlane.positive),
      ),
      AppMenuEntry(
        label: 'Mirror copy to the left',
        icon: Icons.flip_to_back,
        enabled: sel.isNotEmpty,
        onSelected: () => mirrorCopy(MirrorAxis.x, MirrorPlane.negative),
      ),
      AppMenuEntry(
        label: 'Mirror copy to the back',
        icon: Icons.flip_to_back,
        enabled: sel.isNotEmpty,
        onSelected: () => mirrorCopy(MirrorAxis.y, MirrorPlane.positive),
      ),
      AppMenuEntry(
        label: 'Mirror copy to the front',
        icon: Icons.flip_to_back,
        enabled: sel.isNotEmpty,
        onSelected: () => mirrorCopy(MirrorAxis.y, MirrorPlane.negative),
      ),
    ];
    final mirrorMenu = AppMenuButton(icon: Icons.flip, tooltip: 'Mirror or flip the selection', entries: mirrorEntries);
    final undo = ToolButton(icon: Icons.undo, tooltip: 'Undo (Ctrl+Z)', onPressed: editor.canUndo ? ed.undo : null);
    final redo = ToolButton(icon: Icons.redo, tooltip: 'Redo (Ctrl+Shift+Z)', onPressed: editor.canRedo ? ed.redo : null);
    const divider = SizedBox(height: 24, child: VerticalDivider(width: Space.lg));

    // the same edit actions as labelled menu rows, for narrow windows
    final moreMenu = AppMenuButton(
      icon: Icons.more_vert,
      tooltip: 'More actions',
      entries: [
        AppMenuEntry(label: 'Duplicate', icon: Icons.content_copy, hint: 'Ctrl+D', enabled: sel.isNotEmpty, onSelected: duplicate),
        AppMenuEntry(label: 'Array…', icon: Icons.grid_view, enabled: sel.isNotEmpty, onSelected: () => showArrayDialog(context)),
        ...mirrorEntries.map(
          (e) => AppMenuEntry(label: e.label, icon: e.icon, enabled: e.enabled, dividerBefore: e.dividerBefore, onSelected: e.onSelected),
        ),
        AppMenuEntry(label: 'Group', icon: Icons.join_full, enabled: sel.length >= 2, dividerBefore: true, onSelected: groupSelection),
        AppMenuEntry(
          label: 'Ungroup',
          icon: Icons.call_split,
          enabled: selectedGroup != null,
          onSelected: () => ed.ungroup(selectedGroup!),
        ),
        AppMenuEntry(label: 'Toggle hole', icon: Icons.panorama_fish_eye, enabled: sel.isNotEmpty, onSelected: () => ed.toggleHole(sel)),
        AppMenuEntry(
          label: 'Delete',
          icon: Icons.delete_outline,
          hint: 'Del',
          enabled: sel.isNotEmpty,
          dividerBefore: true,
          onSelected: () => ed.delete(sel),
        ),
        AppMenuEntry(
          label: panMode ? 'Orbit mode' : 'Pan mode',
          icon: Icons.pan_tool_alt_outlined,
          dividerBefore: true,
          onSelected: ref.read(panModeProvider.notifier).toggle,
        ),
        AppMenuEntry(label: 'Frame all', icon: Icons.center_focus_strong, onSelected: frameAll),
        AppMenuEntry(
          label: darkTheme ? 'Light theme' : 'Dark theme',
          icon: darkTheme ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          onSelected: toggleTheme,
        ),
      ],
    );

    final wideActions = <Widget>[
      fileMenu,
      divider,
      undo,
      redo,
      divider,
      ToolButton(icon: Icons.content_copy, tooltip: 'Duplicate (Ctrl+D)', onPressed: sel.isEmpty ? null : duplicate),
      ToolButton(icon: Icons.grid_view, tooltip: 'Array…', onPressed: sel.isEmpty ? null : () => showArrayDialog(context)),
      alignMenu,
      mirrorMenu,
      ToolButton(icon: Icons.delete_outline, tooltip: 'Delete (Del)', onPressed: sel.isEmpty ? null : () => ed.delete(sel)),
      ToolButton(icon: Icons.join_full, tooltip: 'Group (union)', onPressed: sel.length < 2 ? null : groupSelection),
      ToolButton(icon: Icons.call_split, tooltip: 'Ungroup', onPressed: selectedGroup == null ? null : () => ed.ungroup(selectedGroup)),
      ToolButton(icon: Icons.panorama_fish_eye, tooltip: 'Toggle hole', onPressed: sel.isEmpty ? null : () => ed.toggleHole(sel)),
      divider,
      ToolButton(
        icon: Icons.pan_tool_alt_outlined,
        tooltip: 'Pan mode',
        active: panMode,
        onPressed: ref.read(panModeProvider.notifier).toggle,
      ),
      ToolButton(icon: Icons.center_focus_strong, tooltip: 'Frame all', onPressed: frameAll),
      ToolButton(
        icon: darkTheme ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        tooltip: darkTheme ? 'Switch to the light theme' : 'Switch to the dark theme',
        onPressed: toggleTheme,
      ),
      const SizedBox(width: Space.sm),
    ];
    // on a narrow window the side panel lives in a drawer; its button is in the toolbar rather than a floating
    // button that would sit on top of the status bar
    final panelButton = Builder(
      builder: (c) => ToolButton(icon: Icons.tune, tooltip: 'Open the side panel', onPressed: Scaffold.of(c).openEndDrawer),
    );
    final compactActions = <Widget>[fileMenu, undo, redo, panelButton, moreMenu];

    final workspaceSwitch = SegmentedButton<Workspace>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: const [
        ButtonSegment(value: Workspace.design, label: Text('Design')),
        ButtonSegment(value: Workspace.cnc, label: Text('CNC')),
        ButtonSegment(value: Workspace.laser, label: Text('Laser')),
      ],
      selected: {workspace},
      onSelectionChanged: (s) => ref.read(workspaceProvider.notifier).select(s.single),
    );

    const sidebar = _Sidebar();

    // Arrow keys nudge the selection by the grid step (1 mm when snapping is off); Shift moves x10.
    final unit = snapNow.enabled ? snapNow.step : 1.0;
    final nudgeBindings = <ShortcutActivator, VoidCallback>{
      for (final (key, vx, vy, vz) in [
        (LogicalKeyboardKey.arrowLeft, -1.0, 0.0, 0.0),
        (LogicalKeyboardKey.arrowRight, 1.0, 0.0, 0.0),
        (LogicalKeyboardKey.arrowUp, 0.0, 1.0, 0.0),
        (LogicalKeyboardKey.arrowDown, 0.0, -1.0, 0.0),
        (LogicalKeyboardKey.pageUp, 0.0, 0.0, 1.0),
        (LogicalKeyboardKey.pageDown, 0.0, 0.0, -1.0),
      ])
        for (final shift in [false, true])
          SingleActivator(key, shift: shift): () {
            if (sel.isEmpty) return;
            final k = unit * (shift ? 10 : 1);
            ed.nudgeSelection(sel, dx: vx * k, dy: vy * k, dz: vz * k, snap: snapNow.effective);
          },
    };

    return CallbackShortcuts(
      bindings: {
        ...nudgeBindings,
        const SingleActivator(LogicalKeyboardKey.delete): () {
          if (sel.isNotEmpty) ed.delete(sel);
        },
        const SingleActivator(LogicalKeyboardKey.keyD, control: true): () {
          if (sel.isNotEmpty) duplicate();
        },
        const SingleActivator(LogicalKeyboardKey.keyD, meta: true): () {
          if (sel.isNotEmpty) duplicate();
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): ed.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): ed.redo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): ed.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true): ed.redo,
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= Breakpoints.sidebar;
            final compact = box.maxWidth < Breakpoints.compact;
            return Scaffold(
              appBar: AppBar(
                title: compact
                    ? const Text('EmpuCAD')
                    : Row(
                        children: [
                          const Text('EmpuCAD'),
                          const SizedBox(width: Space.lg),
                          Flexible(child: workspaceSwitch),
                        ],
                      ),
                actions: compact ? compactActions : wideActions,
                toolbarHeight: Sizes.toolbarHeight,
                // narrow windows have no room for the workspace switch beside the title
                bottom: compact
                    ? PreferredSize(
                        preferredSize: const Size.fromHeight(Sizes.toolbarHeight),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: Space.sm),
                          child: workspaceSwitch,
                        ),
                      )
                    : null,
              ),
              endDrawer: wide ? null : const Drawer(child: SafeArea(child: sidebar)),
              body: Column(
                children: [
                  Expanded(
                    child: wide
                        ? const Row(
                            children: [
                              Expanded(child: Viewport()),
                              VerticalDivider(width: 1),
                              SizedBox(width: Sizes.sidebarWidth, child: sidebar),
                            ],
                          )
                        : const Viewport(),
                  ),
                  const WorkspaceStatusBar(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Shape palette and inspector always; the CNC or laser panel follows the active workspace.
class _Sidebar extends ConsumerWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workspaceProvider);
    return SingleChildScrollView(
      child: Column(
        children: [
          const ShapePalette(),
          const OutlinerPanel(),
          const InspectorPanel(),
          switch (ws) {
            Workspace.design => const SizedBox.shrink(),
            Workspace.cnc => const CamPanel(),
            Workspace.laser => const LaserPanel(),
          },
        ],
      ),
    );
  }
}

/// Lists what did not survive importing a DabbleCAD design, so nothing is lost silently.
Future<void> _showImportNotes(BuildContext context, List<String> notes, {String title = 'Imported with some changes'}) => showDialog<void>(
  context: context,
  builder: (c) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final n in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(n)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('OK'))],
  ),
);
