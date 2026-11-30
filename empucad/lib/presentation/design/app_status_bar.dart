import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';
import 'palette_context.dart';

/// The thin bar at the bottom of the workspace: a primary message on the left, small facts and controls
/// on the right.
class AppStatusBar extends StatelessWidget {
  const AppStatusBar({super.key, required this.message, this.note, this.trailing = const []});
  final String message;

  /// A caveat shown beside the message in the warning colour, e.g. "locked".
  final String? note;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: note == null ? message : '$message, $note',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(p.surface),
          border: Border(top: BorderSide(color: Color(p.border))),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Sizes.denseTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: Color(p.text)),
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(width: Space.sm),
                  Icon(Icons.info_outline, size: Sizes.iconSm, color: Color(p.warning)),
                  const SizedBox(width: Space.xs),
                  Text(note!, style: theme.textTheme.bodySmall?.copyWith(color: Color(p.warning))),
                ],
                const Spacer(),
                ...trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
