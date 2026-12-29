// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_mode.dart';
import 'package:catch_ui/src/components/catch_field_geometry_scope_variant.dart';
import 'package:catch_ui/src/components/catch_section_surface_layout.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:flutter/widgets.dart';

/// The filled box a section's rows sit in: the whole list on Apple platforms,
/// one row of it on Android. Pressing a row fills the box to its sides.
class CatchSectionSurface extends StatelessWidget {
  const CatchSectionSurface({super.key, this.corners, required this.child});

  /// Null takes the block's own corners.
  final BorderRadius? corners;
  final Widget child;

  /// How far the rows, and the section's heading, sit in from the box's sides.
  static const double inset = CatchSpacing.s4;

  @override
  Widget build(BuildContext context) => CatchSurface(
    padding: CatchSurfacePadding.none,
    corners: corners,
    child: ClipRRect(
      borderRadius: corners ?? CatchSurface.tileCornersOf(context),
      child: CatchFieldGeometryScope(
        gutterOwnership: CatchFieldGeometryScopeMode.container,
        interactionShape: CatchFieldGeometryScopeVariant.sectionClipped,
        interactionOutsets: const EdgeInsets.symmetric(horizontal: inset),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: inset),
          // The guest app's menus keep the room they had.
          child: CatchRootScope.registerOf(context) == CatchRegister.quiet
              ? CatchSectionSurfaceLayout(child: child)
              : child,
        ),
      ),
    ),
  );
}
