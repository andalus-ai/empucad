import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/placement.dart';
import '../../domain/entities/scene_node.dart';
import '../../domain/ports/geometry_engine.dart';
import '../state/editor_notifier.dart';
import '../state/engine_providers.dart';
import '../state/selection_notifier.dart';
import 'text_dialog.dart';

void _tell(BuildContext context, String message) {
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Ask for text and add it to the design next to what is already there, selected.
Future<void> addTextNode(BuildContext context, WidgetRef ref) async {
  final r = await showTextDialog(context);
  if (r == null) return;
  final ed = ref.read(editorProvider.notifier);
  try {
    final built = await ref.read(textNodesProvider).create(r.spec, id: ed.nextId(), thickness: r.thickness);
    final n = ref.read(documentProvider).roots.length;
    final node = built.node.withPlacement(Placement(x: 25.0 * (n % 5), y: 25.0 * (n ~/ 5)));
    ed.addNode(node);
    ref.read(selectionProvider.notifier).select(node.id);
    if (built.warnings.isNotEmpty) _tell(context, built.warnings.join('\n'));
  } on InvalidInputFailure catch (e) {
    _tell(context, e.message);
  }
}

/// Edit the text of an existing text node, keeping where it is and how thick it is.
Future<void> editTextNode(BuildContext context, WidgetRef ref, OutlineNode node) async {
  final current = node.text;
  if (current == null) return;
  final r = await showTextDialog(context, initial: current);
  if (r == null || r.spec == current) return;
  try {
    final built = await ref.read(textNodesProvider).update(node, r.spec);
    ref.read(editorProvider.notifier).replaceNode(built.node);
    if (built.warnings.isNotEmpty) _tell(context, built.warnings.join('\n'));
  } on InvalidInputFailure catch (e) {
    _tell(context, e.message);
  }
}
