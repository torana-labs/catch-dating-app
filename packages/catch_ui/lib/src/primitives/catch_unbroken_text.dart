// catch_ui: internal
import 'package:flutter/widgets.dart';

/// A [Text] in which a time, a date and a price stay on one line: "10:58 AM",
/// "12 Dec" and "Rs 400" never break at their space.
///
/// It keeps [data] as it was written, for a finder and a screen reader, and
/// draws it with no-break spaces.
class CatchUnbrokenText extends Text {
  const CatchUnbrokenText(
    super.data, {
    super.key,
    super.style,
    super.textAlign,
    super.maxLines,
    super.overflow,
  });

  static final RegExp _pairs = RegExp(
    r'(?<=\d) (?=[AP]M\b)'
    r'|(?<=\b\d{1,2}) (?=(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec))'
    r'|(?<=\b(?:Rs|[A-Z]{3})) (?=\d)',
  );

  /// Whether [text] holds something that must not break.
  static bool changes(String text) => _pairs.hasMatch(text);

  @override
  Widget build(BuildContext context) {
    // What a Text draws, without a second Text inside this one.
    return Text(
      data!.replaceAll(_pairs, '\u00A0'),
      semanticsLabel: data,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    ).build(context);
  }
}
