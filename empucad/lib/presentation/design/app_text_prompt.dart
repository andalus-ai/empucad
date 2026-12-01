import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

/// Asks for one line of text (rename, name a copy, ...). Returns null if cancelled. Enter confirms, and a
/// blank answer cannot be confirmed.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initial = '',
  String label = 'Name',
  String confirmLabel = 'OK',
}) => showDialog<String>(
  context: context,
  builder: (_) => _Prompt(title: title, initial: initial, label: label, confirmLabel: confirmLabel),
);

class _Prompt extends StatefulWidget {
  const _Prompt({required this.title, required this.initial, required this.label, required this.confirmLabel});
  final String title, initial, label, confirmLabel;
  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  late final TextEditingController _c = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _valid => _c.text.trim().isNotEmpty;
  void _submit() {
    if (_valid) Navigator.of(context).pop(_c.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: Sizes.dialogWidth,
      child: TextField(
        controller: _c,
        autofocus: true,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(labelText: widget.label, isDense: true, border: const OutlineInputBorder()),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
      FilledButton(onPressed: _valid ? _submit : null, child: Text(widget.confirmLabel)),
    ],
  );
}
