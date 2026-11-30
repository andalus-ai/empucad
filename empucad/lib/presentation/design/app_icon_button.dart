import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

/// Icon button with a required tooltip (which is also its screen-reader label) and a hit target no
/// smaller than [Sizes.minTarget]. `null` onPressed renders it disabled.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.dense = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  /// Smaller target for dense lists ([Sizes.denseTarget]); toolbars keep the default.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      icon: Icon(icon, size: dense ? Sizes.iconSm + 2 : Sizes.iconMd),
      tooltip: tooltip,
      onPressed: onPressed,
      isSelected: selected,
      constraints: BoxConstraints(
        minWidth: dense ? Sizes.denseTarget : Sizes.minTarget,
        minHeight: dense ? Sizes.denseTarget : Sizes.minTarget,
      ),
      padding: dense ? EdgeInsets.zero : null,
      style: selected
          ? IconButton.styleFrom(backgroundColor: scheme.primary.withValues(alpha: 0.18), foregroundColor: scheme.primary)
          : null,
    );
  }
}
