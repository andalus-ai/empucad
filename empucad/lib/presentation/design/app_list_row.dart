import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';
import 'palette_context.dart';

/// One row of a selectable list: indent, leading widget, title, trailing actions. Handles the selected
/// highlight, hover, keyboard focus and screen-reader semantics so every list in the app behaves alike.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    required this.semanticLabel,
    this.leading,
    this.trailing = const [],
    this.selected = false,
    this.dimmed = false,
    this.indent = 0,
    this.onTap,
    this.onDoubleTap,
  });

  final String title;

  /// What a screen reader says for the whole row (include state such as "hidden").
  final String semanticLabel;
  final Widget? leading;
  final List<Widget> trailing;
  final bool selected, dimmed;

  /// Nesting level; each level indents by [Space.lg].
  final int indent;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    final text = dimmed ? Color(p.textMuted) : Color(p.text);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? Color(p.accent).withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.sm),
          onTap: onTap,
          onDoubleTap: onDoubleTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.denseTarget),
            child: Padding(
              padding: EdgeInsets.only(left: Space.xs + indent * Space.lg),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: Space.sm)],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: text, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                    ),
                  ),
                  ...trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
