import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

/// Fields side by side with the standard gap. Replaces hand-spaced `Row`/`Expanded`/`SizedBox` stacks.
class FieldRow extends StatelessWidget {
  const FieldRow(this.children, {super.key, this.flex});
  final List<Widget> children;

  /// Relative widths, one per child. Equal widths when omitted.
  final List<int>? flex;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: Space.field),
        Expanded(flex: flex != null && i < flex!.length ? flex![i] : 1, child: children[i]),
      ],
    ],
  );
}
