import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:flutter/widgets.dart';

/// Removes the floating shell obstruction from state placement.
///
/// The caller owns empty/error content and its alignment.
class CatchStateViewport extends StatelessWidget {
  const CatchStateViewport({
    super.key,
    required this.child,
    this.accountForBottomOverlay = true,
  });

  /// Centers progress in a bounded body while its data-dependent layout is
  /// unknown.
  const CatchStateViewport.loading({
    super.key,
    this.accountForBottomOverlay = true,
  }) : child = const CatchLoadingIndicator();

  final Widget child;
  final bool accountForBottomOverlay;

  @override
  Widget build(BuildContext context) {
    final bottomOverlayInset = accountForBottomOverlay
        ? CatchTabViewportScope.bottomOverlayInsetOf(context)
        : 0.0;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomOverlayInset),
      child: child,
    );
  }
}
