import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

/// One row of an [AppMenuButton].
class AppMenuEntry {
  const AppMenuEntry({
    required this.label,
    required this.onSelected,
    this.icon,
    this.hint,
    this.enabled = true,
    this.dividerBefore = false,
  });
  final String label;
  final VoidCallback onSelected;
  final IconData? icon;

  /// Short note on the right, e.g. a shortcut ("Ctrl+D").
  final String? hint;
  final bool enabled;
  final bool dividerBefore;
}

/// A menu of labelled actions. Labels beat mystery icons: use this for anything that is not used constantly.
/// With a [label] the button shows text; without one it is an icon button.
class AppMenuButton extends StatelessWidget {
  const AppMenuButton({super.key, required this.icon, required this.tooltip, required this.entries, this.label});
  final IconData icon;
  final String tooltip;
  final String? label;
  final List<AppMenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final anyEnabled = entries.any((e) => e.enabled);
    return PopupMenuButton<int>(
      tooltip: tooltip,
      enabled: anyEnabled,
      onSelected: (i) => entries[i].onSelected(),
      icon: label == null ? Icon(icon, size: Sizes.iconMd) : null,
      child: label == null
          ? null
          : ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.minTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: Sizes.iconMd, color: anyEnabled ? null : theme.disabledColor),
                    const SizedBox(width: Space.xs),
                    Text(label!, style: theme.textTheme.labelLarge),
                    const Icon(Icons.arrow_drop_down, size: Sizes.iconMd),
                  ],
                ),
              ),
            ),
      itemBuilder: (_) => [
        for (var i = 0; i < entries.length; i++) ...[
          if (entries[i].dividerBefore && i > 0) const PopupMenuDivider(),
          PopupMenuItem<int>(
            value: i,
            enabled: entries[i].enabled,
            child: Row(
              children: [
                if (entries[i].icon != null) ...[Icon(entries[i].icon, size: Sizes.iconMd), const SizedBox(width: Space.md)],
                Expanded(child: Text(entries[i].label)),
                if (entries[i].hint != null)
                  Padding(
                    padding: const EdgeInsets.only(left: Space.lg),
                    child: Text(entries[i].hint!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
