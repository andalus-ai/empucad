import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';
import '../../domain/entities/text_spec.dart';
import '../design/app_notice.dart';
import '../design/app_number_input.dart';
import '../design/field_row.dart';

final class TextDialogResult {
  const TextDialogResult(this.spec, this.thickness);
  final TextSpec spec;

  /// Extrusion thickness in mm (only asked when creating).
  final double thickness;
}

/// Create (initial == null) or edit text. Validates as you type; the confirm button stays off until the
/// settings are acceptable, and the reason is shown.
Future<TextDialogResult?> showTextDialog(BuildContext context, {TextSpec? initial}) => showDialog<TextDialogResult>(
  context: context,
  builder: (_) => _TextDialog(initial: initial),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.initial});
  final TextSpec? initial;
  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.initial?.text ?? '');
  late double? _size = widget.initial?.sizeMm ?? 10;
  late double? _spacing = widget.initial?.letterSpacingMm ?? 0;
  late double? _lines = widget.initial?.lineSpacing ?? 1;
  double? _thickness = 2;
  late TextAlign _align = widget.initial?.align ?? TextAlign.left;

  bool get _creating => widget.initial == null;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  TextSpec? get _spec => _size == null || _spacing == null || _lines == null
      ? null
      : TextSpec(text: _text.text, sizeMm: _size!, letterSpacingMm: _spacing!, lineSpacing: _lines!, align: _align);

  /// What is wrong right now, or null.
  String? get _problem {
    final spec = _spec;
    if (spec == null) return 'Check the numbers.';
    if (_creating && (_thickness == null || _thickness! <= 0)) return 'Thickness must be greater than zero.';
    // an empty box is not an error worth shouting about yet
    return _text.text.trim().isEmpty ? null : spec.validate();
  }

  bool get _ready => _spec != null && _text.text.trim().isNotEmpty && _problem == null;

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return AlertDialog(
      title: Text(_creating ? 'Add text' : 'Edit text'),
      content: SizedBox(
        width: Sizes.dialogWidth,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _text,
                autofocus: true,
                minLines: 2,
                maxLines: 6,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Text',
                  hintText: 'Type here. Press Enter for a new line.',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: Space.md),
              FieldRow([
                AppNumberInput(label: 'Height', initial: _size ?? 10, suffix: 'mm', onChanged: (v) => setState(() => _size = v)),
                AppNumberInput(
                  label: 'Letter spacing',
                  initial: _spacing ?? 0,
                  suffix: 'mm',
                  signed: true,
                  onChanged: (v) => setState(() => _spacing = v),
                ),
              ]),
              const SizedBox(height: Space.sm),
              FieldRow([
                AppNumberInput(label: 'Line spacing', initial: _lines ?? 1, suffix: '×', onChanged: (v) => setState(() => _lines = v)),
                if (_creating)
                  AppNumberInput(
                    label: 'Thickness',
                    initial: _thickness ?? 2,
                    suffix: 'mm',
                    onChanged: (v) => setState(() => _thickness = v),
                  ),
              ]),
              const SizedBox(height: Space.md),
              SegmentedButton<TextAlign>(
                segments: const [
                  ButtonSegment(value: TextAlign.left, icon: Icon(Icons.format_align_left), label: Text('Left')),
                  ButtonSegment(value: TextAlign.center, icon: Icon(Icons.format_align_center), label: Text('Centre')),
                  ButtonSegment(value: TextAlign.right, icon: Icon(Icons.format_align_right), label: Text('Right')),
                ],
                selected: {_align},
                onSelectionChanged: (s) => setState(() => _align = s.single),
              ),
              if (problem != null) ...[const SizedBox(height: Space.md), AppNotice(problem, kind: NoticeKind.warning)],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: _ready ? () => Navigator.of(context).pop(TextDialogResult(_spec!, _thickness ?? 2)) : null,
          child: Text(_creating ? 'Add text' : 'Apply'),
        ),
      ],
    );
  }
}
