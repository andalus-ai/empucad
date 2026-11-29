import 'package:flutter/material.dart';

import '../../core/design/tokens.dart';

extension PaletteContext on BuildContext {
  /// The palette matching the current theme brightness.
  Palette get palette => Theme.of(this).brightness == Brightness.dark ? Palette.dark : Palette.light;
}
