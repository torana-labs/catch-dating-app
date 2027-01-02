// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_row_clip_scope.dart';
import 'package:catch_ui/src/components/catch_section_surface_layout.dart';
import 'package:catch_ui/src/primitives/catch_row_tap_layout.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:flutter/widgets.dart';

/// The filled box a section's rows sit in: the whole list on Apple platforms,
/// one row of it on Android. Pressing a row fills the box to its sides, and a
/// tap anywhere between those sides is a tap on the row.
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
      child: CatchRowClipScope(
        clips: true,
        child: CatchRowTapLayout(
          inset: inset,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: inset),
            child: CatchSectionSurfaceLayout(child: child),
          ),
        ),
      ),
    ),
  );
}
