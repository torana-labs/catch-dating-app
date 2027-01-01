part of 'catch_button.dart';

// How much room a button's words need, at the reader's text size.

extension _ButtonMeasures on CatchButton {
  /// Whether it is words without a box, which start where the content starts.
  /// A quiet button that fills its width is centered in it like any other.
  bool get _bare =>
      variant == CatchButtonVariant.quiet &&
      !fullWidth &&
      !_row &&
      !_text &&
      !_command;

  /// Whether it is the small button, in the fill of a row's button.
  bool get _small => _row || size == CatchButtonSize.sm && !_bare;

  _ButtonSizeSpec get _spec => _bare
      ? _ButtonSizeSpec.words
      : _small
      ? _ButtonSizeSpec.row
      : _ButtonSizeSpec.page;

  /// What stays clear on each side of the label. A button that fills its width
  /// centers its label, so only a long one comes this near the edge; an answer
  /// has its width from the others, so a long one may come nearer still.
  double get _leastPadding => _chosen != null
      ? CatchSpacing.s2
      : fullWidth
      ? math.min(_spec.padding, CatchButtonTokens.leastPaddingX)
      : _spec.padding;

  double _lineWidth(BuildContext context, double side) {
    final (style, sides, gap) = _text
        ? (
            textStyle ?? CatchTextStyles.titleS(context),
            padding.resolve(Directionality.of(context)).horizontal,
            leadingGap,
          )
        : _command
        ? (CatchTextStyles.control(context), 0.0, CatchSpacing.s2)
        : (_spec.textStyle(context), side * 2, CatchSpacing.micro6);
    final icons = [
      for (final icon in [?leading, ?trailing])
        gap +
            switch (icon) {
              CatchIcon(:final size) || Icon(:final size?) => size,
              _ => CatchIconSize.md,
            },
    ];
    return math.max(
      CatchPlatformTokens.minimumInteractiveExtent,
      icons.fold(_textWidth(context, label, style) + sides, (a, b) => a + b),
    );
  }
}

double _textWidth(BuildContext context, String text, TextStyle style) =>
    _textSize(context, text, style).width.ceilToDouble();

/// The size of [text] on one line at the reader's text size.
Size _textSize(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}
