import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// One run of a [CatchLinkedText]: plain words, or words that open
/// something when tapped.
@immutable
class CatchTextSegment {
  /// Plain words.
  const CatchTextSegment(this.text) : onTap = null;

  /// Linked words. A null [onTap], such as a document with no configured
  /// address, draws them as plain words.
  const CatchTextSegment.link(this.text, {required this.onTap});

  /// The words, already localized.
  final String text;

  /// What a tap opens; null for plain words.
  final VoidCallback? onTap;

  /// Splits a localized [template] around its [marks], the placeholder
  /// strings a translation was given in place of each link, and returns the
  /// runs in order. Text between marks becomes plain segments.
  static List<CatchTextSegment> fill(
    String template,
    Map<String, CatchTextSegment> marks,
  ) {
    final segments = <CatchTextSegment>[];
    var rest = template;
    while (rest.isNotEmpty) {
      var at = -1;
      String? mark;
      for (final candidate in marks.keys) {
        final index = rest.indexOf(candidate);
        if (index >= 0 && (at < 0 || index < at)) {
          at = index;
          mark = candidate;
        }
      }
      if (mark == null) {
        segments.add(CatchTextSegment(rest));
        break;
      }
      if (at > 0) segments.add(CatchTextSegment(rest.substring(0, at)));
      segments.add(marks[mark]!);
      rest = rest.substring(at + mark.length);
    }
    return segments;
  }
}

/// A short line of supporting text with some words linked inline, such as
/// the terms line under a sign-in field.
///
/// The line is quiet ink with its links a step darker and underlined, so they
/// read as links without a button's weight. A link with no [CatchTextSegment.onTap]
/// reads as plain text. Keep it to a sentence; a set of actions belongs in
/// buttons.
class CatchLinkedText extends StatefulWidget {
  const CatchLinkedText({super.key, required this.segments, this.align});

  /// The runs in reading order, plain and linked.
  final List<CatchTextSegment> segments;

  /// How the line aligns; null follows the text direction.
  final TextAlign? align;

  @override
  State<CatchLinkedText> createState() => _CatchLinkedTextState();
}

class _CatchLinkedTextState extends State<CatchLinkedText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _recognizer(int index) {
    while (_recognizers.length <= index) {
      _recognizers.add(TapGestureRecognizer());
    }
    return _recognizers[index];
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final linkStyle = CatchTextStyles.supporting(
      context,
      color: t.ink2,
    ).copyWith(decoration: TextDecoration.underline, decorationColor: t.ink3);

    var links = 0;
    final spans = <InlineSpan>[
      for (final segment in widget.segments)
        if (segment.onTap case final onTap?)
          TextSpan(
            text: segment.text,
            style: linkStyle,
            recognizer: _recognizer(links++)..onTap = onTap,
          )
        else
          TextSpan(text: segment.text),
    ];

    return Text.rich(
      TextSpan(children: spans),
      textAlign: widget.align,
      style: CatchTextStyles.supporting(context, color: t.ink3),
    );
  }
}
