import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

/// What to show when there is nothing to show: say why and what to do next.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({super.key, required this.icon, required this.message, this.title, this.action});
  final IconData icon;
  final String message;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: Sizes.iconLg, color: muted),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) Text(title!, style: theme.textTheme.titleSmall),
                Text(message, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                if (action != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.sm),
                    child: action,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
