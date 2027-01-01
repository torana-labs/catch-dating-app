// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_tab_bar.dart';
import 'package:catch_ui/src/patterns/catch_app_shell.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Lays a screen out as though the shell's bottom bar were there while that bar
/// steps aside for another page's dock.
///
/// Without it the page under the one with the dock grows by the bar's height,
/// so a list near its end moves as the page above opens, and is somewhere else
/// when that page closes. The page the bar steps aside for, and a sheet, take
/// the room ([keep] false).
class CatchShellBarInset extends StatelessWidget {
  const CatchShellBarInset({
    super.key,
    required this.keep,
    required this.child,
  });

  final bool keep;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final yielded = CatchShellScope.maybeOf(context)?.yieldedExtent ?? 0;
    final room = keep ? yielded : 0.0;
    final covered = room > 0 && CatchTabBar.floatsFor(context);
    final below = room > 0 && !covered;
    final scope = context
        .dependOnInheritedWidgetOfExactType<CatchTabViewportScope>();
    // Always in the tree, so a bar coming or going never rebuilds the screen's
    // state.
    return ColoredBox(
      color: CatchTokens.of(context).ground,
      child: Padding(
        padding: EdgeInsets.only(bottom: below ? room : 0),
        child: MediaQuery.removePadding(
          context: context,
          removeBottom: below,
          child: CatchTabViewportScope(
            index: scope?.index ?? 0,
            bottomOverlayInset: covered ? room : scope?.bottomOverlayInset ?? 0,
            bottomBarPlacement: covered
                ? CatchTabViewportScopePlacement.floating
                : below
                ? CatchTabViewportScopePlacement.anchored
                : scope?.bottomBarPlacement ??
                      CatchTabViewportScopePlacement.none,
            child: child,
          ),
        ),
      ),
    );
  }
}
