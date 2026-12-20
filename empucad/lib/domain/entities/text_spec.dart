enum TextAlign { left, center, right }

/// How a piece of text was made, kept on its outline node so it can be edited later.
final class TextSpec {
  const TextSpec({
    required this.text,
    this.sizeMm = 10,
    this.letterSpacingMm = 0,
    this.lineSpacing = 1,
    this.align = TextAlign.left,
  });

  final String text;

  /// Height of capital letters, mm.
  final double sizeMm;
  final double letterSpacingMm;

  /// Multiplier on the font's natural line height.
  final double lineSpacing;
  final TextAlign align;

  static const maxChars = 2000;

  /// A readable problem with these settings, or null if they are fine.
  String? validate() {
    if (text.trim().isEmpty) return 'Type some text.';
    if (text.length > maxChars) return 'That is too long (the limit is $maxChars characters).';
    if (!sizeMm.isFinite || sizeMm < 0.1 || sizeMm > 1000) return 'Text height must be between 0.1 and 1000 mm.';
    if (!letterSpacingMm.isFinite || letterSpacingMm < -sizeMm || letterSpacingMm > sizeMm * 3) return 'Letter spacing is out of range for this text height.';
    if (!lineSpacing.isFinite || lineSpacing < 0.3 || lineSpacing > 5) return 'Line spacing must be between 0.3 and 5.';
    return null;
  }

  /// A short label for the object list: the first non-empty line, trimmed.
  String get label {
    final line = text.split('\n').map((l) => l.trim()).firstWhere((l) => l.isNotEmpty, orElse: () => 'Text');
    return line.length > 24 ? '${line.substring(0, 24)}…' : line;
  }

  TextSpec copyWith({String? text, double? sizeMm, double? letterSpacingMm, double? lineSpacing, TextAlign? align}) => TextSpec(
        text: text ?? this.text,
        sizeMm: sizeMm ?? this.sizeMm,
        letterSpacingMm: letterSpacingMm ?? this.letterSpacingMm,
        lineSpacing: lineSpacing ?? this.lineSpacing,
        align: align ?? this.align,
      );

  @override
  bool operator ==(Object o) =>
      o is TextSpec && o.text == text && o.sizeMm == sizeMm && o.letterSpacingMm == letterSpacingMm && o.lineSpacing == lineSpacing && o.align == align;
  @override
  int get hashCode => Object.hash(text, sizeMm, letterSpacingMm, lineSpacing, align);
}
