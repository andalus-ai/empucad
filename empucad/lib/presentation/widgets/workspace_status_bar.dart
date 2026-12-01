import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/selection_info.dart';
import '../../core/design/tokens.dart';
import '../design/app_icon_button.dart';
import '../design/app_menu_button.dart';
import '../design/app_status_bar.dart';
import '../state/editor_notifier.dart';
import '../state/selection_notifier.dart';
import '../state/ui_state.dart';

/// Selection facts (what, how big, any lock/hide caveat) and the snap controls.
class WorkspaceStatusBar extends ConsumerWidget {
  const WorkspaceStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(documentProvider);
    final sel = ref.watch(selectionProvider);
    final snap = ref.watch(snapProvider);
    final snapNotifier = ref.read(snapProvider.notifier);
    final info = SelectionInfo.of(doc, sel);
    return AppStatusBar(
      message: info.text,
      note: info.note,
      trailing: [
        AppIconButton(
          dense: true,
          icon: Icons.grid_on,
          tooltip: snap.enabled ? 'Snap to grid is on (arrow keys move by the grid step)' : 'Snap to grid is off',
          selected: snap.enabled,
          onPressed: snapNotifier.toggle,
        ),
        AppMenuButton(
          icon: Icons.straighten,
          label: '${SelectionInfo.formatMm(snap.step)} mm',
          tooltip: 'Grid step',
          entries: [
            for (final s in SnapState.steps)
              AppMenuEntry(label: '${SelectionInfo.formatMm(s)} mm', onSelected: () => snapNotifier.setStep(s)),
          ],
        ),
        const SizedBox(width: Space.sm),
        Text(
          'Shift+arrows: ×10',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
