import 'package:flutter/material.dart';

import '../design/app_icon_button.dart';

/// Toolbar icon button. A thin wrapper over [AppIconButton] that keeps the `active` name used by callers.
class ToolButton extends StatelessWidget {
  const ToolButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.active = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) => AppIconButton(icon: icon, tooltip: tooltip, onPressed: onPressed, selected: active);
}
