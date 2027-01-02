import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_section_part.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:material_ui/material_ui.dart';

/// Two short fields of one fact, such as a start and an end, in equal halves of
/// the row.
///
/// They stack, the first on top, when either of [values], the text the boxes
/// show, needs more than a half at the reader's text size, so neither is cut.
class CatchFieldLanes extends StatelessWidget with CatchOutlinedField {
  const CatchFieldLanes.paired({
    super.key,
    required this.children,
    required this.values,
  }) : assert(children.length == 2 && values.length == 2);

  final List<Widget> children;
  final List<String> values;

  /// The width an outlined box needs to show [value] on one line.
  static double _boxWidth(BuildContext context, String value) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: CatchTextStyles.fieldRowValue(
          context,
          color: CatchTokens.of(context).ink,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    // The slack is the cursor's, which a text entry keeps free even at rest.
    final width =
        painter.width.ceilToDouble() +
        2 *
            (CatchFieldTokens.boxHorizontalPadding +
                CatchFieldTokens.boxBorderWidth) +
        CatchFieldTokens.stepperValueSlack;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = CatchStackGap.g16;
        final half =
            (constraints.maxWidth -
                gap.resolve(CatchRootScope.sizeClassOf(context))) /
            2;
        final beside = values.every(
          (value) => _boxWidth(context, value) <= half,
        );
        return CatchStack(
          direction: beside
              ? CatchStackDirection.row
              : CatchStackDirection.column,
          gap: beside ? gap : CatchStackGap.g24,
          equal: beside,
          children: children,
        );
      },
    );
  }
}
