import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/scene_node.dart';
import '../state/editor_notifier.dart';
import '../state/selection_notifier.dart';
import '../../core/design/tokens.dart';
import '../design/app_empty_state.dart';
import '../design/field_row.dart';
import 'number_field.dart';
import 'text_actions.dart';
import 'panel_section.dart';

/// Edits the single selected node: size (shapes), position, rotation, hole flag.
class InspectorPanel extends ConsumerWidget {
  const InspectorPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(documentProvider);
    final sel = ref.watch(selectionProvider);
    final node = sel.length == 1 ? doc.find(sel.single) : null;
    if (node == null) {
      return PanelSection(
        title: 'Inspector',
        child: sel.isEmpty
            ? const AppEmptyState(icon: Icons.ads_click, message: 'Select a shape to edit it.')
            : AppEmptyState(
                icon: Icons.select_all,
                message: '${sel.length} selected. Select a single shape to edit its size and position.',
              ),
      );
    }
    final ed = ref.read(editorProvider.notifier);
    final keep = ref.watch(keepProportionsProvider);
    final p = node.placement;
    Widget row(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: FieldRow(children),
    );

    return PanelSection(
      title: node.name,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Hole'),
          Switch(value: node.isHole, onChanged: (_) => ed.toggleHole({node.id})),
        ],
      ),
      child: Column(
        children: [
          if (node is ShapeNode) ...[
            if (node.kind == ShapeKind.box)
              row([
                NumberField(
                  label: 'Width',
                  value: node.width,
                  min: 0.01,
                  onCommit: (v) => ed.resize(node.id, width: v),
                ),
                NumberField(
                  label: 'Depth',
                  value: node.depth,
                  min: 0.01,
                  onCommit: (v) => ed.resize(node.id, depth: v),
                ),
              ])
            else
              row([
                NumberField(
                  label: 'Diameter',
                  value: node.width,
                  min: 0.01,
                  onCommit: (v) => ed.resize(node.id, width: v),
                ),
              ]),
            row([
              NumberField(
                label: 'Height',
                value: node.height,
                min: 0.01,
                onCommit: (v) => ed.resize(node.id, height: v),
              ),
            ]),
          ],
          if (node is MeshNode) ...[
            row([
              NumberField(
                label: 'Width',
                value: node.width,
                min: 0.01,
                onCommit: (v) => ed.resizeMesh(node.id, width: v, keepAspect: keep),
              ),
              NumberField(
                label: 'Depth',
                value: node.depth,
                min: 0.01,
                onCommit: (v) => ed.resizeMesh(node.id, depth: v, keepAspect: keep),
              ),
              NumberField(
                label: 'Height',
                value: node.height,
                min: 0.01,
                onCommit: (v) => ed.resizeMesh(node.id, height: v, keepAspect: keep),
              ),
            ]),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Keep proportions'),
              value: keep,
              onChanged: ref.read(keepProportionsProvider.notifier).set,
            ),
          ],
          if (node is OutlineNode)
            row([NumberField(label: 'Thickness', value: node.height, min: 0.01, onCommit: (v) => ed.setOutlineHeight(node.id, v))]),
          if (node is OutlineNode && node.text != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit text…'),
                  onPressed: () => editTextNode(context, ref, node),
                ),
              ),
            ),
          row([
            NumberField(
              label: 'X',
              value: p.x,
              onCommit: (v) => ed.setPlacement(node.id, p.copyWith(x: v)),
            ),
            NumberField(
              label: 'Y',
              value: p.y,
              onCommit: (v) => ed.setPlacement(node.id, p.copyWith(y: v)),
            ),
            NumberField(
              label: 'Z',
              value: p.z,
              onCommit: (v) => ed.setPlacement(node.id, p.copyWith(z: v)),
            ),
          ]),
          row([
            NumberField(
              label: 'Rot X',
              value: p.rx,
              suffix: '°',
              onCommit: (v) => ed.setPlacement(node.id, p.copyWith(rx: v)),
            ),
            NumberField(
              label: 'Rot Y',
              value: p.ry,
              suffix: '°',
              onCommit: (v) => ed.setPlacement(node.id, p.copyWith(ry: v)),
            ),
            NumberField(
              label: 'Rot Z',
              value: p.rz,
              suffix: '°',
              onCommit: (v) => ed.setPlacement(node.id, p.copyWith(rz: v)),
            ),
          ]),
        ],
      ),
    );
  }
}
