import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_tab_bar.dart';
import 'package:catch_ui/src/components/catch_tab_bar_item.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:catch_ui/src/primitives/catch_overlay_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Where the shell put the navigation, for the screens inside it.
@immutable
class CatchShellScopeData {
  const CatchShellScopeData({
    required this.navigationPlacement,
    this.bottomBarShown = false,
    this.yieldedExtent = 0,
  });

  /// Bottom, rail or sidebar (never auto). How much a floating bottom bar
  /// covers is [CatchTabViewportScope]'s to say.
  final CatchTabBarPlacement navigationPlacement;

  /// Whether a bar is across the bottom of the shell now: false beside a rail
  /// or a sidebar, and while the bar steps aside.
  final bool bottomBarShown;

  /// How much of the window the bottom bar takes when it is back, while it steps
  /// aside for one page's own dock; zero otherwise. Every other page keeps that
  /// room, so the page under the one with the dock stays where it was.
  final double yieldedExtent;

  @override
  bool operator ==(Object other) =>
      other is CatchShellScopeData &&
      other.navigationPlacement == navigationPlacement &&
      other.bottomBarShown == bottomBarShown &&
      other.yieldedExtent == yieldedExtent;

  @override
  int get hashCode =>
      Object.hash(navigationPlacement, bottomBarShown, yieldedExtent);
}

/// Where a [CatchAppShell] hears which screens have a bottom bar of their own,
/// a dock or a thread's composer, so its own steps aside for the one on top. `CatchScreen` reports
/// itself; nothing else does.
abstract interface class CatchShellDocks {
  /// Whether the shell itself is on stage. A page over the whole shell takes
  /// it off stage, and then what is on top inside it has not changed.
  bool get onStage;

  /// Records whether [screen] is on top with a bottom bar of its own. The shell
  /// follows on the next frame.
  void report(Object screen, {required bool onTop});
}

/// Publishes a [CatchAppShell]'s navigation placement to the screens inside
/// it. [CatchAppShell] is its only provider.
class CatchShellScope extends InheritedWidget {
  const CatchShellScope({
    super.key,
    required this.data,
    this.docks,
    required super.child,
  });

  final CatchShellScopeData data;

  /// Null in a shell whose bar stays whatever the screen has.
  final CatchShellDocks? docks;

  static CatchShellScopeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchShellScope>()?.data;

  /// The shell's [docks], or null when its bar never steps aside for one.
  static CatchShellDocks? docksOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchShellScope>()?.docks;

  @override
  bool updateShouldNotify(CatchShellScope oldWidget) =>
      data != oldWidget.data || docks != oldWidget.docks;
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
/// it covers through [CatchTabViewportScope]. The screen gets a semantics container of its
/// own, so a route's modal barrier hides only the screen behind it and the
/// navigation stays reachable to screen readers.
///
/// With [navigationYieldsToDock] the bottom bar also steps aside while the
/// screen on top is an inner page with a bar dock or a message thread, so two
/// bars never stack; a rail or a sidebar stays.
///
/// A shell with no destinations (a guest who has not signed in) has no
/// navigation; it may hold a [dock] across the bottom instead, which sits
/// below the screen as an anchored bottom bar does and steps aside for the
/// keyboard the same way.
///
/// The system's AppShell also slots the top bar, the dock and the body,
/// because a web page has one of each. In Flutter the router's navigator is
/// [child] and every route brings its own CatchScreen with those slots.
class CatchAppShell extends StatefulWidget {
  const CatchAppShell({
    super.key,
    required CatchTabBar<Object?> this.navigation,
    this.navigationYieldsToDock = false,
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
  }) : navigation = null,
       navigationYieldsToDock = false;

  final CatchTabBar<Object?>? navigation;

  /// Whether the bottom bar steps aside for an inner page's own bar dock or a
  /// thread's composer. A tab's root keeps the bar, dock or not: it is the way
  /// to the other tabs.
  final bool navigationYieldsToDock;

  /// The bar across the bottom of a shell without navigation.
  final CatchDock? dock;

  /// The screen, usually the router's navigator.
  final Widget child;

  /// Drawn over the navigation and the screen: an organizer switcher sheet, a
  /// toast.
  final Widget? overlay;

  @override
  State<CatchAppShell> createState() => _CatchAppShellState();
}

class _CatchAppShellState extends State<CatchAppShell>
    implements CatchShellDocks {
  final Set<Object> _docked = Set<Object>.identity();
  bool _yields = false;
  bool _settling = false;

  @override
  bool get onStage => TickerMode.getValuesNotifier(context).value.enabled;

  @override
  void report(Object screen, {required bool onTop}) {
    final changed = onTop ? _docked.add(screen) : _docked.remove(screen);
    if (!changed || _settling) return;
    _settling = true;
    // Screens report while the frame builds or lays out, below a shell that
    // has already built. Settling once it ends also lets one docked page take
    // over from another without the bar coming back between them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _settling = false;
      if (!mounted || _yields == _docked.isNotEmpty) return;
      setState(() => _yields = _docked.isNotEmpty);
    });
  }

  @override
  Widget build(BuildContext context) {
    final navigation = widget.navigation;
    final bar = navigation ?? widget.dock;
    final placement =
        navigation?.placementOf(context) ?? CatchTabBarPlacement.bottom;
    final bottom = placement == CatchTabBarPlacement.bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final yields = widget.navigationYieldsToDock && _yields;
    final aside = keyboard || yields;
    final barShown = bar != null && (!bottom || !aside);
    // A dock never floats: it sits below the screen.
    final floats =
        navigation != null &&
        bottom &&
        barShown &&
        CatchTabBar.floatsFor(context);
    final anchored = bottom && barShown && !floats;
    final bottomInset = floats ? CatchTabBar.reservedBottomInset(context) : 0.0;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final overlay = widget.overlay;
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
            bottomBarShown: bottom && barShown,
            yieldedExtent: navigation != null && bottom && yields && !keyboard
                ? CatchTabBar.bottomExtentOf(context)
                : 0,
          ),
          docks: widget.navigationYieldsToDock ? this : null,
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
            child: Semantics(container: true, child: widget.child),
          ),
        ),
      ),
    );
    // The shell reports its screen's scrolling to a dock across the bottom, as
    // a scaffold does for its own dock, so the dock takes the ground of the
    // page above it.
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
          if (overlay != null)
            Positioned.fill(child: CatchOverlayScope(child: overlay)),
        ],
      ),
    );
  }
}
