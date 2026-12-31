// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_variant.dart';
import 'package:catch_ui/src/components/catch_field_interaction_plane_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The band a list row paints for hover, press and selection, from the field
/// geometry it is mounted in and its laid-out [width].
///
/// A contained section clips it. When the row viewport proves the row's
/// interaction plane spans its page or pane, the band runs square to both
/// edges, as a field row's does. Otherwise it is a tile that bleeds
/// [tileBleed] past each side with rounded corners.
CatchRowBand catchIndexRowBand(
  BuildContext context,
  double width, {
  required double tileBleed,
}) {
  if (CatchFieldGeometryScope.maybeInteractionShapeOf(context) ==
      CatchFieldGeometryScopeVariant.sectionClipped) {
    // The section's box clips it, so the band runs to the box's own sides.
    return (
      outsets:
          CatchFieldGeometryScope.explicitInteractionOutsetsOf(context) ??
          EdgeInsets.zero,
      radius: BorderRadius.zero,
    );
  }
  final outsets =
      CatchFieldGeometryScope.explicitInteractionOutsetsOf(context) ??
      CatchFieldInteractionPlaneScope.outsetsOf(context);
  if (CatchRowViewport.matches(context, width + outsets.horizontal) == true) {
    return (outsets: outsets, radius: BorderRadius.zero);
  }
  return (
    outsets: EdgeInsets.symmetric(horizontal: tileBleed),
    radius: BorderRadius.circular(CatchRadius.md),
  );
}

/// The width a row's title takes on one line.
double catchIndexRowTitleWidth(
  BuildContext context,
  String title,
  TextStyle? style,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: title,
      style:
          style ??
          CatchTextVariant.titleRow.style(
            CatchRootScope.sizeClassOf(context),
            register: CatchRootScope.registerOf(context),
            inList: true,
          ),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}
