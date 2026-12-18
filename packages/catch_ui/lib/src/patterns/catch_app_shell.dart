import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_tab_bar.dart';
import 'package:catch_ui/src/components/catch_tab_bar_item.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Where the shell put the navigation, for the screens inside it.
@immutable
class CatchShellScopeData {
  const CatchShellScopeData({
    required this.navigationPlacement,
    this.bottomInset = 0,
  });

  /// Bottom, rail or sidebar (never auto).
  final CatchTabBarPlacement navigationPlacement;

  /// How much of the screen's bottom edge a floating bottom bar covers,
  /// the device inset included. Zero when the bar sits below the screen (it
  /// then takes the device inset itself), while the keyboard hides it, and
  /// beside a rail or sidebar.
  final double bottomInset;

  @override
  bool operator ==(Object other) =>
      other is CatchShellScopeData &&
      other.navigationPlacement == navigationPlacement &&
      other.bottomInset == bottomInset;

  @override
  int get hashCode => Object.hash(navigationPlacement, bottomInset);
}

/// Publishes a [CatchAppShell]'s navigation placement to the screens inside
/// it. [CatchAppShell] is its only provider.
class CatchShellScope extends InheritedWidget {
  const CatchShellScope({super.key, required this.data, required super.child});

  final CatchShellScopeData data;

  static CatchShellScopeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchShellScope>()?.data;

  /// Whether a shell holds this screen.
  static bool inShellOf(BuildContext context) => maybeOf(context) != null;

  @override
  bool updateShouldNotify(CatchShellScope oldWidget) => data != oldWidget.data;
}

/// The frame of an app: it places the navigation by size class and hosts the
/// screen.
///
/// Inside a CatchRoot, a [CatchTabBar] with the auto layout is a bottom bar
/// under 600 px, with the screen above it; a 96 px rail from 600 and a 240 px
/// sidebar from 840, with the screen beside it. The shell draws nothing of its
/// own, no colour and no line: the navigation and the screen own their
/// grounds. While the keyboard is up the bottom bar steps aside, and where the
/// platform floats the bottom bar over the screen the shell reports how much
/// it covers through [CatchShellScope], as it does to legacy screens through
/// [CatchTabViewportScope]. The screen gets a semantics container of its
/// own, so a route's modal barrier hides only the screen behind it and the
/// navigation stays reachable to screen readers.
///
/// A shell with no destinations (a guest who has not signed in) has no
/// navigation; it may hold a [dock] across the bottom instead, which sits
/// below the screen as an anchored bottom bar does and steps aside for the
/// keyboard the same way.
///
/// The system's AppShell also slots the top bar, the dock and the body,
/// because a web page has one of each. In Flutter the router's navigator is
/// [child] and every route brings its own CatchScreen with those slots.
class CatchAppShell extends StatelessWidget {
  const CatchAppShell({
    super.key,
    required CatchTabBar<Object?> this.navigation,
    required this.child,
    this.overlay,
  }) : dock = null;

  /// A shell with no destinations: the screen, with [dock] across the bottom
  /// when there is one.
  const CatchAppShell.withoutNavigation({
    super.key,
    this.dock,
    required this.child,
    this.overlay,
  }) : navigation = null;

  final CatchTabBar<Object?>? navigation;

  /// The bar across the bottom of a shell without navigation.
  final CatchDock? dock;

  /// The screen, usually the router's navigator.
  final Widget child;

  /// Drawn over the navigation and the screen: an organizer switcher sheet, a
  /// toast.
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final navigation = this.navigation;
    final bar = navigation ?? dock;
    final placement =
        navigation?.placementOf(context) ?? CatchTabBarPlacement.bottom;
    final bottom = placement == CatchTabBarPlacement.bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final barShown = bar != null && (!bottom || !keyboard);
    // A dock never floats: it sits below the screen.
    final floats =
        navigation != null &&
        bottom &&
        barShown &&
        CatchTabBar.floatsFor(context);
    final anchored = bottom && barShown && !floats;
    final bottomInset = floats ? CatchTabBar.reservedBottomInset(context) : 0.0;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final overlay = this.overlay;
    // The screen keeps its key and its place in the tree whatever the
    // placement, so a rotation or the keyboard never rebuilds the navigator.
    final screen = Expanded(
      key: const ValueKey<String>('catch_app_shell.screen'),
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: anchored,
        removeLeft: !bottom && ltr,
        removeRight: !bottom && !ltr,
        child: CatchShellScope(
          data: CatchShellScopeData(
            navigationPlacement: placement,
            bottomInset: bottomInset,
          ),
          child: CatchTabViewportScope(
            index: navigation?.activeIndex ?? 0,
            bottomOverlayInset: bottomInset,
            bottomBarPlacement: floats
                ? CatchTabViewportScopePlacement.floating
                : anchored
                ? CatchTabViewportScopePlacement.anchored
                : CatchTabViewportScopePlacement.none,
            // Every route of a navigator child brings a modal barrier, which
            // drops the semantics painted before it in its container. Its own
            // container keeps the barrier from hiding the navigation.
            child: Semantics(container: true, child: child),
          ),
        ),
      ),
    );
    // The shell reports its screen's scrolling to a dock across the bottom, as
    // a scaffold does for its own dock, so the dock takes the ground of the
    // page above it and its hairline while that page runs on beneath.
    return ScrollNotificationObserver(
      child: Stack(
        children: [
          Positioned.fill(
            child: Flex(
              direction: bottom ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!bottom && bar != null) bar,
                screen,
                if (anchored) bar,
              ],
            ),
          ),
          if (floats) Positioned(left: 0, right: 0, bottom: 0, child: bar),
          if (overlay != null) Positioned.fill(child: overlay),
        ],
      ),
    );
  }
}
