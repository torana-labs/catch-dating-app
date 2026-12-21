import 'package:material_ui/material_ui.dart';

enum CatchTabViewportScopePlacement { none, anchored, floating }

/// Route-neutral active-page and bottom-obstruction metrics for shared layouts.
class CatchTabViewportScope extends InheritedWidget {
  const CatchTabViewportScope({
    super.key,
    required this.index,
    this.bottomOverlayInset = 0,
    this.bottomBarPlacement = CatchTabViewportScopePlacement.none,
    required super.child,
  });

  final int index;
  final double bottomOverlayInset;
  final CatchTabViewportScopePlacement bottomBarPlacement;

  static int? maybeIndexOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<CatchTabViewportScope>()
        ?.index;
  }

  /// How much of the page's bottom edge a floating bar covers, the device
  /// inset included: the one clearance for overlays (menus, centred states,
  /// field reveal) that sit over the page rather than end its scroll.
  static double bottomOverlayInsetOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<CatchTabViewportScope>()
            ?.bottomOverlayInset ??
        0;
  }

  /// The one bottom clearance for the end of a page's scroll: [extra] plus
  /// whatever covers the bottom of the page.
  ///
  /// A floating shell publishes its complete physical obstruction, including
  /// the device safe area, through [bottomOverlayInset]. Anchored shell chrome
  /// already reduces the body viewport and therefore publishes zero, as does
  /// the screen frame for a body a dock keeps clear. Outside a shell, or while a
  /// shell has no bottom chrome, the device safe area is the obstruction. It
  /// is read from [MediaQueryData.padding], which drops to zero while the
  /// keyboard covers the home indicator, so no gap opens above the keyboard.
  static double scrollTerminalClearanceOf(
    BuildContext context, {
    double extra = 0,
  }) {
    final activeTab = context
        .dependOnInheritedWidgetOfExactType<CatchTabViewportScope>();
    switch (activeTab?.bottomBarPlacement) {
      case CatchTabViewportScopePlacement.floating:
        return activeTab!.bottomOverlayInset + extra;
      case CatchTabViewportScopePlacement.anchored:
        return extra;
      case CatchTabViewportScopePlacement.none:
      case null:
        break;
    }
    final mediaQuery = MediaQuery.maybeOf(context);
    return (mediaQuery?.padding.bottom ?? 0) + extra;
  }

  @override
  bool updateShouldNotify(CatchTabViewportScope oldWidget) =>
      index != oldWidget.index ||
      bottomOverlayInset != oldWidget.bottomOverlayInset ||
      bottomBarPlacement != oldWidget.bottomBarPlacement;
}
