import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_divided_field_interaction_scope.dart';
import 'package:catch_ui/src/components/catch_divided_field_interaction_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_variant.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_divider.dart';
import 'package:catch_ui/src/primitives/catch_row_lines_layout.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:material_ui/material_ui.dart';

/// Explicit composition boundary for reusable Field rows that do not own a
/// titled or surfaced `CatchSection`.
///
/// Use [CatchFieldLanes.single] when a small reusable widget returns one Field
/// row for a parent section. Use [CatchFieldLanes.divided] when this boundary
/// owns a compact group and therefore also owns the separators between rows.
/// Use [CatchFieldLanes.paired] for two short boxed fields of one fact, such as
/// a start and an end. This keeps field gutter and divider ownership visible in the widget tree
/// without introducing another surface.
class CatchFieldLanes extends StatelessWidget {
  const CatchFieldLanes.single({super.key, required this.child})
    : children = const [],
      icons = false,
      pairedValues = null;

  /// Declares field-lane ownership around a specialized layout whose spacing
  /// is intentionally not a simple divided row list (for example, a phone
  /// field paired with a country-code control).
  const CatchFieldLanes.custom({super.key, required this.child})
    : children = const [],
      icons = false,
      pairedValues = null;

  const CatchFieldLanes.divided({super.key, required this.children})
    : assert(children.length > 0),
      child = null,
      icons = false,
      pairedValues = null;

  /// Two outlined boxes in equal halves of the row. They stack, the first on
  /// top, when either of [values], the text the boxes show, needs more than a
  /// half at the reader's text size, so neither is ever cut.
  const CatchFieldLanes.paired({
    super.key,
    required this.children,
    required List<String> values,
    this.icons = false,
  }) : assert(children.length == 2 && values.length == 2),
       child = null,
       pairedValues = values;

  final List<Widget> children;
  final Widget? child;

  /// What the two boxes of [CatchFieldLanes.paired] show.
  final List<String>? pairedValues;

  /// Whether the two boxes end in an icon, as a date's and a time's do.
  final bool icons;

  /// The width an outlined box needs to show [value] on one line.
  double _boxWidth(BuildContext context, String value) {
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
        CatchFieldTokens.stepperValueSlack +
        (icons ? CatchFieldTokens.boxSlotGap + CatchIconSize.control : 0);
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final pairedValues = this.pairedValues;
    if (pairedValues != null) {
      return LayoutBuilder(
        builder: (context, constraints) {
          const gap = CatchStackGap.g16;
          final half =
              (constraints.maxWidth -
                  gap.resolve(CatchRootScope.sizeClassOf(context))) /
              2;
          final beside = pairedValues.every(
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
    final rowChildren = children;
    final content = rowChildren.isEmpty
        ? child!
        : CatchRowLinesLayout(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < rowChildren.length; index++) ...[
                  if (index > 0)
                    const CatchRowDividerLayout.asDrawn(
                      child: CatchDivider.fieldRow(),
                    ),
                  rowChildren[index],
                ],
              ],
            ),
          );
    if (rowChildren.isEmpty) return content;
    return CatchFieldGeometryScope(
      gutterOwnership: CatchFieldGeometryScopeMode.container,
      interactionOutsets: CatchFieldGeometryScope.explicitInteractionOutsetsOf(
        context,
      ),
      interactionShape:
          CatchFieldGeometryScope.maybeInteractionShapeOf(context) ??
          (CatchDividedFieldInteractionScope.interactionOf(context) ==
                  CatchDividedFieldInteractionScopeMode.fullBleed
              ? CatchFieldGeometryScopeVariant.fullBleedBand
              : CatchFieldGeometryScopeVariant.roundedTile),
      child: content,
    );
  }
}
