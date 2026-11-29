import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';
import 'palette_context.dart';

/// A message with a status. The kind is shown by an icon AND announced as text to screen readers, so it
/// never relies on colour alone.
class AppNotice extends StatelessWidget {
  const AppNotice(this.message, {super.key, this.kind = NoticeKind.info, this.onDismiss});
  final String message;
  final NoticeKind kind;
  final VoidCallback? onDismiss;

  static IconData iconOf(NoticeKind k) => switch (k) {
    NoticeKind.info => Icons.info_outline,
    NoticeKind.success => Icons.check_circle_outline,
    NoticeKind.warning => Icons.warning_amber_rounded,
    NoticeKind.error => Icons.error_outline,
  };

  static String labelOf(NoticeKind k) => switch (k) {
    NoticeKind.info => 'Note',
    NoticeKind.success => 'Done',
    NoticeKind.warning => 'Warning',
    NoticeKind.error => 'Error',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accent = Color(p.colorOf(kind));
    return Semantics(
      container: true,
      liveRegion: true,
      label: '${labelOf(kind)}: $message',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(p.noticeBackground(kind)),
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: accent.withValues(alpha: 0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Space.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(iconOf(kind), size: Sizes.iconMd, color: accent),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(message, style: TextStyle(color: Color(p.text), fontSize: 13, height: 1.3)),
              ),
              if (onDismiss != null)
                InkResponse(
                  onTap: onDismiss,
                  radius: 16,
                  child: Padding(
                    padding: const EdgeInsets.only(left: Space.sm),
                    child: Icon(Icons.close, size: Sizes.iconSm, color: Color(p.textMuted)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Several notices of one kind, capped so a flood of warnings cannot push the panel off screen.
class NoticeList extends StatelessWidget {
  const NoticeList(this.messages, {super.key, this.kind = NoticeKind.warning, this.maxVisible = 5});
  final List<String> messages;
  final NoticeKind kind;
  final int maxVisible;

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) return const SizedBox.shrink();
    final shown = messages.take(maxVisible).toList();
    final more = messages.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: AppNotice(m, kind: kind),
          ),
        if (more > 0)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text('…and $more more', style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}
