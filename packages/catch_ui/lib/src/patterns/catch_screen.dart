import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner.dart';
import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:catch_ui/src/components/catch_banner_status_scope.dart';
import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_top_bar.dart';
import 'package:catch_ui/src/patterns/catch_app_shell.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:catch_ui/src/patterns/catch_screen_body_viewport.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:material_ui/material_ui.dart';

/// What a screen tells the parts inside it.
@immutable
class CatchScreenScopeData {
  const CatchScreenScopeData({
    required this.scrolled,
    this.contentBelow = false,
    this.ground,
  });

  static const double _scrolledAfter = 4;

  /// Whether the body has scrolled past 4 px: the top bar shows its hairline
  /// and a `subject` bar turns solid.
  final bool scrolled;

  /// Whether the body's content runs on below the viewport: a pane dock
  /// shows its hairline only then.
  final bool contentBelow;

  /// The ground of the page whose body scrolled: the dock and the fade above
  /// it paint it, so they and the page are one surface. Null until the body
  /// first lays out.
  final Color? ground;

  /// This data after [notification] from the body, or null when it is not
  /// the body's own vertical scroll. A tab the shell keeps offstage still
  /// lays out; while [listener] is on stage, only the visible tab counts.
  CatchScreenScopeData? after(
    Notification notification,
    BuildContext listener,
  ) {
    final (depth, metrics, source) = switch (notification) {
      ScrollNotification(:final depth, :final metrics, :final context) => (
        depth,
        metrics,
        context,
      ),
      ScrollMetricsNotification(:final depth, :final metrics, :final context) =>
        (depth, metrics, context),
      _ => (-1, null, null),
    };
    if (depth != 0 || metrics == null || metrics.axis != Axis.vertical) {
      return null;
    }
    final live = source != null && source.mounted;
    if (live &&
        TickerMode.getValuesNotifier(source).value.enabled !=
            TickerMode.getValuesNotifier(listener).value.enabled) {
      return null;
    }
    return CatchScreenScopeData(
      scrolled: metrics.pixels > _scrolledAfter,
      contentBelow: metrics.extentAfter > precisionErrorTolerance,
      ground:
          (live ? Scaffold.maybeOf(source)?.widget.backgroundColor : null) ??
          ground,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CatchScreenScopeData &&
      other.scrolled == scrolled &&
      other.contentBelow == contentBelow &&
      other.ground == ground;

  @override
  int get hashCode => Object.hash(scrolled, contentBelow, ground);
}

/// Publishes a screen's scroll state to its top bar, body and dock.
/// [CatchScreen] provides it for its frame. A dock in a scaffold follows the
/// scaffold's scroll itself.
class CatchScreenScope extends InheritedWidget {
  const CatchScreenScope({super.key, required this.data, required super.child});

  final CatchScreenScopeData data;

  static CatchScreenScopeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchScreenScope>()?.data;

  /// False outside a screen.
  static bool scrolledOf(BuildContext context) =>
      maybeOf(context)?.scrolled ?? false;

  /// False outside a screen.
  static bool contentBelowOf(BuildContext context) =>
      maybeOf(context)?.contentBelow ?? false;

  @override
  bool updateShouldNotify(CatchScreenScope oldWidget) => data != oldWidget.data;
}

/// One screen's frame, inside a [CatchAppShell] or alone: the top bar, the
/// body, the dock and an overlay.
///
/// It owns the scroll state the top bar and the dock read
/// ([CatchScreenScope]: scrolled once the body's vertical scroll passes 4 px,
/// content below while the body runs on under the dock). It places the top bar
/// above the body, or over it for a `subject` bar so the hero runs under the
/// status bar; and it keeps the body and the dock clear of a floating bottom
/// bar the shell reports through [CatchTabViewportScope].
///
/// A `bar` dock lies over the end of the body: the page scrolls under it and
/// fades into its own ground above the actions
/// ([CatchDockTokens.fadeExtent]), with no fill of its own and no line. Taps
/// pass through the fade. A `card` or `pane` dock sits below the body. The
/// dock chooses `bar` or `card` from the size class.
///
/// An inner page's `bar` dock takes the place of the shell's bottom bar
/// ([CatchAppShell.navigationYieldsToDock]): the frame reports it, and shows
/// the dock once the bar has stepped aside, so the two never show together
/// and the dock never moves. A page is inner when its top bar has back or
/// close, or is a step of a flow.
///
/// The frame is the only owner of a page's vertical scroll. By default it
/// scrolls [body] and ends it clear of whatever covers the bottom of the page
/// (`CatchTabViewportScope.scrollTerminalClearanceOf`: the dock and its fade,
/// a floating bar, or the device's bottom inset); [fill] lays the body out at least as tall as the
/// page. [CatchScreen.fixed] holds a body that fills the frame and scrolls
/// itself, such as a message list; it ends its own scroll with the same
/// clearance.
///
/// App-wide statuses (offline) show as a banner under the top bar, or under
/// the status bar on a screen without one, and the screen clears them for
/// what it contains so no nested frame repeats them.
///
/// The frame is hosted in the one canonical Material scaffold, so snackbars,
/// keyboard insets and Material ink behave as on every other screen.
class CatchScreen extends StatefulWidget {
  const CatchScreen({
    super.key,
    this.topBar,
    required this.body,
    this.dock,
    this.overlay,
    this.fill = false,
  }) : _fixed = false,
       _fullBleed = false;

  /// A body that fills the frame and owns its scrolling: a message list, a
  /// map, a pane layout. The screen still listens to its scroll.
  const CatchScreen.fixed({
    super.key,
    this.topBar,
    required this.body,
    this.dock,
    this.overlay,
  }) : _fixed = true,
       fill = false,
       _fullBleed = false;

  /// A screen drawn edge to edge with no top bar, no dock and no status
  /// banner: a map, a splash, a welcome. [body] runs under the status bar and
  /// the home indicator and places its own controls clear of them.
  const CatchScreen.fullBleed({super.key, required this.body, this.overlay})
    : topBar = null,
      dock = null,
      _fixed = true,
      fill = false,
      _fullBleed = true;

  final CatchTopBar? topBar;
  final Widget body;
  final CatchDock? dock;

  /// Drawn over the body and the top bar: a sheet scrim, a toast, a spotlight.
  final Widget? overlay;

  /// Lays the scrolled body out at least as tall as the page, so a column in
  /// it can share the height with Expanded and Spacer.
  final bool fill;

  final bool _fixed;
  final bool _fullBleed;

  @override
  State<CatchScreen> createState() => _CatchScreenState();
}

class _CatchScreenState extends State<CatchScreen> {
  CatchScreenScopeData _data = const CatchScreenScopeData(scrolled: false);

  /// The shell whose bottom bar steps aside for this screen's dock, if any.
  CatchShellDocks? _shellDocks;

  /// Turns as this page is popped, which rebuilds nothing in it.
  Animation<double>? _routeAnimation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reportDock();
  }

  @override
  void didUpdateWidget(CatchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reportDock();
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_handleRouteStatus);
    _shellDocks?.report(this, onTop: false);
    super.dispose();
  }

  /// Whether this is an inner page whose bar dock replaces the shell's
  /// bottom bar.
  bool _replacesShellBar(BuildContext context) {
    final topBar = widget.topBar;
    return CatchShellScope.docksOf(context) != null &&
        widget.dock?.placementOf(context) == CatchDockPlacement.bar &&
        topBar != null &&
        (topBar.back != null || topBar.variant == CatchTopBarVariant.step) &&
        // A sheet's footer is not the page's dock.
        ModalRoute.of(context) is! PopupRoute;
  }

  void _handleRouteStatus(AnimationStatus status) => _reportDock();

  void _reportDock() {
    final docks = CatchShellScope.docksOf(context);
    if (!identical(docks, _shellDocks)) {
      _shellDocks?.report(this, onTop: false);
      _shellDocks = docks;
    }
    final route = docks == null ? null : ModalRoute.of(context);
    if (!identical(route?.animation, _routeAnimation)) {
      _routeAnimation?.removeStatusListener(_handleRouteStatus);
      _routeAnimation = route?.animation
        ?..addStatusListener(_handleRouteStatus);
    }
    if (docks == null) return;
    final live = TickerMode.valuesOf(context).enabled;
    if (!live && !docks.onStage) return;
    docks.report(
      this,
      onTop: live && _replacesShellBar(context) && _onTop(route),
    );
  }

  /// Whether [route] is the page on top. A sheet or a dialog over it leaves
  /// it there; another page, from the first frame of its push, does not.
  static bool _onTop(ModalRoute<Object?>? route) =>
      route == null ||
      route.isCurrent ||
      route.isActive && (route.secondaryAnimation?.isDismissed ?? true);

  /// Scrolling and metrics changes alike, so a restored or programmatic
  /// offset marks the screen scrolled as a drag does.
  bool _handleScroll(Notification notification) {
    final data = _data.after(notification, context);
    if (data != null && data != _data) setState(() => _data = data);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    final topBar = widget.topBar;
    final dock = widget.dock;
    final overlay = widget.overlay;
    final shellInset = CatchTabViewportScope.bottomOverlayInsetOf(context);
    final overHero = topBar?.variant == CatchTopBarVariant.subject;
    final fullBleed = widget._fullBleed;
    final Widget scrolled = widget._fixed
        ? widget.body
        : CatchScreenBodyViewport(fill: widget.fill, child: widget.body);
    final overBody =
        dock != null && dock.placementOf(context) == CatchDockPlacement.bar;
    // The shell's bar steps aside one frame after this page reports its dock,
    // and comes back as the page leaves. The dock shows only without it.
    final dockShown =
        !_replacesShellBar(context) ||
        !(CatchShellScope.maybeOf(context)?.bottomBarShown ?? false);
    final ground = _data.ground ?? tokens.ground;
    // The banner keeps its own slot, so a status coming or going never
    // changes the ancestry of the body and its focused fields.
    final statuses = fullBleed
        ? const <CatchBannerStatus>[]
        : CatchBannerStatusScope.of(context);
    final Widget banner = statuses.isEmpty
        ? const SizedBox.shrink()
        : CatchBanner.statuses(statuses: statuses);
    final frame = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (topBar != null && !overHero) topBar,
        Expanded(
          child: CustomMultiChildLayout(
            delegate: _DockLayout(overBody: overBody),
            children: [
              LayoutId(
                id: _DockSlot.body,
                // The dock lays out first, so the body knows how much of its
                // end is covered in the same frame.
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final listened = NotificationListener<Notification>(
                      onNotification: _handleScroll,
                      child: CatchBannerStatusScope(
                        statuses: const [],
                        child: CatchScreenBodyInset(
                          covered: constraints is _DockedBodyConstraints
                              ? constraints.covered
                              : null,
                          child: scrolled,
                        ),
                      ),
                    );
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: fullBleed
                              ? listened
                              : SafeArea(
                                  top: topBar == null,
                                  bottom: false,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (!overHero) banner,
                                      Expanded(child: listened),
                                    ],
                                  ),
                                ),
                        ),
                        if (topBar != null && overHero)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [topBar, banner],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              if (dock != null)
                LayoutId(
                  id: _DockSlot.dock,
                  child: Visibility.maintain(
                    visible: dockShown,
                    child: Stack(
                      children: [
                        if (overBody) ...[
                          // Solid ground from the bar down through the shell's
                          // bar and the device inset. It takes the taps meant
                          // for content it hides.
                          Positioned.fill(
                            key: const ValueKey<String>('catch_screen.ground'),
                            top: CatchDockTokens.fadeExtent,
                            child: ColoredBox(color: ground),
                          ),
                          // The fade laps the solid ground, so no seam shows
                          // between them.
                          Positioned(
                            key: const ValueKey<String>('catch_screen.fade'),
                            top: 0,
                            left: 0,
                            right: 0,
                            height:
                                CatchDockTokens.fadeExtent +
                                CatchDockTokens.solidLead,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      ground.withValues(
                                        alpha: CatchOpacity.none,
                                      ),
                                      ground,
                                    ],
                                    stops: const [
                                      0,
                                      CatchDockTokens.fadeExtent /
                                          (CatchDockTokens.fadeExtent +
                                              CatchDockTokens.solidLead),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        Padding(
                          key: const ValueKey<String>('catch_screen.dock'),
                          padding: EdgeInsets.only(
                            top: overBody ? CatchDockTokens.fadeExtent : 0,
                            bottom: shellInset,
                          ),
                          child: MediaQuery.removePadding(
                            context: context,
                            removeBottom: shellInset > 0,
                            child: dock,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    // The one Material scaffold in the app: snackbars, keyboard insets, the
    // primary scroll controller and Material ink all hang off it.
    return Scaffold(
      backgroundColor: tokens.ground,
      body: CatchRowViewport(
        child: CatchScreenScope(
          data: _data,
          // One stack whether or not an overlay shows, so a toast coming and
          // going never rebuilds the frame or loses its scroll position.
          child: Stack(
            children: [
              Positioned.fill(child: frame),
              if (overlay != null) Positioned.fill(child: overlay),
            ],
          ),
        ),
      ),
    );
  }
}

enum _DockSlot { body, dock }

/// Lays the dock out first, then the body: the whole frame for a dock over the
/// body, and the space above it for a dock below.
class _DockLayout extends MultiChildLayoutDelegate {
  _DockLayout({required this.overBody});

  final bool overBody;

  @override
  void performLayout(Size size) {
    if (!hasChild(_DockSlot.dock)) {
      layoutChild(_DockSlot.body, BoxConstraints.tight(size));
      positionChild(_DockSlot.body, Offset.zero);
      return;
    }
    final dock = layoutChild(
      _DockSlot.dock,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
    );
    final top = size.height - dock.height;
    layoutChild(
      _DockSlot.body,
      _DockedBodyConstraints(
        size: overBody ? size : Size(size.width, top),
        covered: overBody ? dock.height : 0,
      ),
    );
    positionChild(_DockSlot.body, Offset.zero);
    positionChild(_DockSlot.dock, Offset(0, top));
  }

  @override
  bool shouldRelayout(_DockLayout oldDelegate) =>
      overBody != oldDelegate.overBody;
}

/// The size of a body with a dock, and how much of its end the dock covers.
class _DockedBodyConstraints extends BoxConstraints {
  _DockedBodyConstraints({required Size size, required this.covered})
    : super.tight(size);

  final double covered;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is _DockedBodyConstraints &&
      other.covered == covered;

  @override
  int get hashCode => Object.hash(super.hashCode, covered);
}
