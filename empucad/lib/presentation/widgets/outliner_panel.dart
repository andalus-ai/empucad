import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/outliner.dart';
import '../../core/design/tokens.dart';
import '../../domain/entities/scene_node.dart';
import '../design/app_empty_state.dart';
import '../design/app_icon_button.dart';
import '../design/app_list_row.dart';
import '../design/app_section.dart';
import '../design/app_text_prompt.dart';
import '../state/editor_notifier.dart';
import '../state/selection_notifier.dart';
import '../state/ui_state.dart';

/// The object tree: every shape and group in the design, with select, rename, hide and lock.
class OutlinerPanel extends ConsumerWidget {
  const OutlinerPanel({super.key});

  /// Taller lists scroll inside the panel instead of pushing the inspector off screen.
  static const _maxHeight = 280.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(documentProvider);
    final collapsed = ref.watch(collapsedGroupsProvider);
    final rows = Outliner.rows(doc, collapsed: collapsed);
    return AppSection(
      title: 'Objects',
      trailing: rows.isEmpty ? null : Text('${doc.allNodes.length}', style: Theme.of(context).textTheme.labelSmall),
      child: rows.isEmpty
          ? const AppEmptyState(
              icon: Icons.layers_outlined,
              message: 'Nothing here yet. Add a shape from the palette, or import one from the File menu.',
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: _maxHeight),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: rows.length,
                itemBuilder: (context, i) => _OutlinerTile(row: rows[i]),
              ),
            ),
    );
  }

  static IconData iconFor(SceneNode n) => switch (n) {
    ShapeNode() => switch (n.kind) {
      ShapeKind.box => Icons.crop_square,
      ShapeKind.cylinder => Icons.circle_outlined,
      ShapeKind.sphere => Icons.sports_basketball_outlined,
      ShapeKind.cone => Icons.change_history,
    },
    GroupNode() => Icons.layers_outlined,
    OutlineNode() => Icons.draw_outlined,
    MeshNode() => Icons.deployed_code_outlined,
  };
}

class _OutlinerTile extends ConsumerWidget {
  const _OutlinerTile({required this.row});
  final OutlinerRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = row.node;
    final selected = ref.watch(selectionProvider.select((s) => s.contains(n.id)));
    final ed = ref.read(editorProvider.notifier);
    final additive =
        HardwareKeyboard.instance.isShiftPressed || HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;

    final state = [if (row.effectivelyHidden) 'hidden', if (row.effectivelyLocked) 'locked'].join(', ');
    return AppListRow(
      title: n.name,
      semanticLabel: '${Outliner.kindLabel(n)} ${n.name}${state.isEmpty ? '' : ', $state'}',
      selected: selected,
      dimmed: row.effectivelyHidden,
      indent: row.depth,
      onTap: () => ref.read(selectionProvider.notifier).select(n.id, additive: additive),
      onDoubleTap: () async {
        final name = await showTextPrompt(context, title: 'Rename', initial: n.name, confirmLabel: 'Rename');
        if (name != null) ed.rename(n.id, name);
      },
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (row.hasChildren)
            AppIconButton(
              dense: true,
              icon: row.expanded ? Icons.expand_more : Icons.chevron_right,
              tooltip: row.expanded ? 'Collapse ${n.name}' : 'Expand ${n.name}',
              onPressed: () => ref.read(collapsedGroupsProvider.notifier).toggle(n.id),
            )
          else
            const SizedBox(width: Sizes.denseTarget),
          Icon(OutlinerPanel.iconFor(n), size: Sizes.iconMd, color: Color(n.color)),
        ],
      ),
      trailing: [
        AppIconButton(
          dense: true,
          icon: n.hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          tooltip: n.hidden ? 'Show ${n.name}' : 'Hide ${n.name}',
          selected: n.hidden,
          onPressed: () => ed.setHidden(n.id, !n.hidden),
        ),
        AppIconButton(
          dense: true,
          icon: n.locked ? Icons.lock_outline : Icons.lock_open_outlined,
          tooltip: n.locked ? 'Unlock ${n.name}' : 'Lock ${n.name}',
          selected: n.locked,
          onPressed: () => ed.setLocked(n.id, !n.locked),
        ),
      ],
    );
  }
}
