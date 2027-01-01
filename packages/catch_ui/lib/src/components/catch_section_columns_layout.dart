import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:flutter/widgets.dart';

/// Stands around a section whose rows share columns under a line of
/// [labels], such as one column for each function of a wedding, and tells
/// [builder] whether every label fits over its column on one line.
///
/// Where one does not, at large text or with many columns, a page says the
/// same in words under each row, so no label is cut.
class CatchSectionColumnsLayout extends StatelessWidget {
  const CatchSectionColumnsLayout({
    super.key,
    required this.labels,
    required this.builder,
  });

  /// Drawn as `CatchTextVariant.labelKicker` in a `CatchStack.gridLine` with
  /// a gap of 4.
  final List<String> labels;
  final Widget Function(BuildContext context, bool fits) builder;

  @override
  Widget build(BuildContext context) {
    final style = CatchTextStyles.kicker(context);
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    var widest = 0.0;
    for (final label in labels) {
      painter
        ..text = TextSpan(text: label, style: style)
        ..layout();
      if (painter.width > widest) widest = painter.width;
    }
    painter.dispose();
    final count = labels.length;
    final least =
        widest * count +
        CatchSpacing.s1 * (count - 1) +
        CatchSectionSurface.inset * 2;
    return LayoutBuilder(
      builder: (context, constraints) =>
          builder(context, count == 0 || least <= constraints.maxWidth),
    );
  }
}
