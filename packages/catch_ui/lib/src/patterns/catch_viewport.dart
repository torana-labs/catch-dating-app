import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/patterns/catch_viewport_geometry.dart';
import 'package:material_ui/material_ui.dart';

/// Local viewport measurement and caller-owned layout selection.
///
/// [CatchViewport.atWidth] picks one of two layouts at a caller-owned
/// threshold; [CatchViewport.box] hands the measured width to its builder.
class CatchViewport extends StatelessWidget {
  const CatchViewport.atWidth({
    super.key,
    required double breakpoint,
    required WidgetBuilder compactBuilder,
    required WidgetBuilder expandedBuilder,
  }) : _selection = (
         compactBuilder: compactBuilder,
         expandedBuilder: expandedBuilder,
         breakpoint: breakpoint,
       ),
       _boxBuilder = null;

  /// Supplies local box geometry without making a feature own measurement.
  const CatchViewport.box({super.key, required CatchViewportBoxBuilder builder})
    : _boxBuilder = builder,
      _selection = null;

  final CatchViewportBoxBuilder? _boxBuilder;
  final ({
    WidgetBuilder compactBuilder,
    WidgetBuilder expandedBuilder,
    double breakpoint,
  })?
  _selection;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (_boxBuilder case final builder?) {
        return builder(
          context,
          CatchViewportGeometry(
            width: width,
            sizeClass: CatchWindowSize.fromWidth(width),
          ),
        );
      }
      final selection = _selection!;
      return width < selection.breakpoint
          ? selection.compactBuilder(context)
          : selection.expandedBuilder(context);
    },
  );
}
