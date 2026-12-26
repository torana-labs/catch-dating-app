import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:flutter/widgets.dart';

/// Terminal breathing room plus the space obstructed by shell or safe area.
///
/// Anchored navigation already reduces the viewport; floating navigation publishes its full inset.
class CatchScrollTerminalGap extends StatelessWidget {
  const CatchScrollTerminalGap({
    super.key,
    this.extra = CatchSpacing.screenPb,
    this.includeSafeArea = true,
  });

  final double extra;
  final bool includeSafeArea;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: includeSafeArea
        ? CatchTabViewportScope.scrollTerminalClearanceOf(context, extra: extra)
        : extra,
  );
}
