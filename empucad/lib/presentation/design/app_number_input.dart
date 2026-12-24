import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A numeric field that reports every keystroke as a number, or null while the text is not a valid number.
/// For dialogs that validate as you type; panels use `NumberField`, which commits on submit.
class AppNumberInput extends StatefulWidget {
  const AppNumberInput({super.key, required this.label, required this.initial, required this.onChanged, this.suffix = '', this.signed = false});
  final String label;
  final double initial;
  final ValueChanged<double?> onChanged;
  final String suffix;
  final bool signed;

  @override
  State<AppNumberInput> createState() => _AppNumberInputState();
}

class _AppNumberInputState extends State<AppNumberInput> {
  late final TextEditingController _c = TextEditingController(text: _fmt(widget.initial));

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        keyboardType: TextInputType.numberWithOptions(decimal: true, signed: widget.signed),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(widget.signed ? r'[-0-9.]' : r'[0-9.]'))],
        onChanged: (t) {
          final v = double.tryParse(t.trim());
          widget.onChanged(v != null && v.isFinite ? v : null);
        },
        decoration: InputDecoration(labelText: widget.label, suffixText: widget.suffix, isDense: true, border: const OutlineInputBorder()),
      );
}
