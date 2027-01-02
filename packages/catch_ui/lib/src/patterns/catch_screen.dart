import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner.dart';
import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:catch_ui/src/components/catch_banner_status_scope.dart';
import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_floating_action.dart';
import 'package:catch_ui/src/components/catch_top_bar.dart';
import 'package:catch_ui/src/foundations/catch_after_layout.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_app_shell.dart';
import 'package:catch_ui/src/patterns/catch_pane_edge_viewport.dart';
import 'package:catch_ui/src/patterns/catch_reading_lane_layout.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:catch_ui/src/patterns/catch_screen_body_viewport.dart';
import 'package:catch_ui/src/patterns/catch_screen_frame_layout.dart';
import 'package:catch_ui/src/patterns/catch_screen_title_scope.dart';
import 'package:catch_ui/src/patterns/catch_shell_bar_inset.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:catch_ui/src/primitives/catch_overlay_scope.dart';
import 'package:flutter/foundation.dart' show internal, precisionErrorTolerance;
import 'package:material_ui/material_ui.dart';

/// What a screen tells the parts inside it.
@immutable
class CatchScreenScopeData {
  const CatchScreenScopeData({
    required this.scrolled,
    bool? titled,
    this.contentBelow = false,
    this.ground,
  }) : titled = titled ?? scrolled;

  static const double _scrolledAfter = 4;

  /// Whether the body has scrolled past 4 px: the top bar shows its hairline.
  final bool scrolled;

  /// Whether a `subject` bar has turned solid: once the page's own heading
  /// ([CatchScreenTitleMarker]) reaches it, or with [scrolled] on a page that marks
  /// none. Its title follows as that heading goes under it.
  final bool titled;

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

  CatchScreenScopeData withTitled(bool titled) => CatchScreenScopeData(
    scrolled: scrolled,
    titled: titled,
    contentBelow: contentBelow,
    ground: ground,
  );

  @override
  bool operator ==(Object other) =>
      other is CatchScreenScopeData &&
      other.scrolled == scrolled &&
      other.titled == titled &&
      other.contentBelow == contentBelow &&
      other.ground == ground;

  @override
  int get hashCode => Object.hash(scrolled, titled, contentBelow, ground);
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

  @override
  bool updateShouldNotify(CatchScreenScope oldWidget) => data != oldWidget.data;
}

/// One screen's frame, inside a [CatchAppShell] or alone: the top bar, the
/// body, the dock, one floating action and an overlay.
///
/// It owns the scroll state the top bar and the dock read
/// ([CatchScreenScope]: scrolled once the body's vertical scroll passes 4 px,
/// content below while the body runs on under the dock), and it keeps the body
/// and the dock clear of a floating bottom bar the shell reports through
/// [CatchTabViewportScope].
///
/// The title. On a phone a `tabHome` or `tool` page starts with a large title
/// and scrolls under its bar, which turns see-through and keeps the title
/// small. The title starts in one of two ways, and the screen says which only
/// by having something to report or not:
///
/// * Without a [titleCard] it stands large on the bar's own line, beside back
///   and the actions, and shrinks as the page scrolls.
/// * With one, it is the first thing in the card, which scrolls away with the
///   page; the bar shows its small title as the card's goes under it.
///
/// A pushed page's bar is floating pieces (back, the title, the actions) with
/// the page fading out behind them; a tab's is one see-through strip. Over a
/// body that scrolls itself ([CatchScreen.fixed]) the title is small from the
/// start, and the body starts below the bar, except a message thread
/// ([CatchScreen.thread]), which runs under it. A step and a live console keep
/// a fixed bar above the body, and a `subject` bar floats over its hero. Medium and expanded windows keep one 56 px
/// row, with the card's other parts under it. [CatchScreenCollapse] is the one
/// value all of it follows.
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
/// close, or is a step of a flow. A [CatchScreen.thread] takes the bar's place
/// too: what stands at its foot, such as the composer, is its own bottom bar.
///
/// The frame is the only owner of a page's vertical scroll. By default it
/// scrolls [body] and ends it clear of whatever covers the bottom of the page
/// (`CatchTabViewportScope.scrollTerminalClearanceOf`: the dock and its fade,
/// a floating bar, or the device's bottom inset); [fill] lays the body out at least as tall as the
/// page. [CatchScreen.fixed] holds a body that fills the frame and scrolls
/// itself, such as a message list; it ends its own scroll with the same
/// clearance.
///
/// A page may have one [floatingAction]. The frame centers it a fixed gap
/// above the dock, the shell's bottom bar or the device's bottom inset,
/// whichever is there, and counts it in the clearance above, so the last row
/// scrolls clear of it. The body keeps its size, and the action is away while
/// the keyboard is open.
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
    this.titleCard,
    required this.body,
    this.dock,
    this.floatingAction,
    this.overlay,
    this.fill = false,
    this.onRefresh,
  }) : assert(
         titleCard == null || topBar != null,
         "A title card shows its bar's title.",
       ),
       _fixed = false,
       _views = false,
       _panes = false,
       _thread = false,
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
       _views = false,
       _panes = false,
       _thread = false,
       titleCard = null,
       floatingAction = null,
       fill = false,
       onRefresh = null,
       _fullBleed = false;

  /// A message thread: a body that scrolls itself under the bar on a phone, so
  /// the messages run behind the bar's floating pieces. A `CatchMessageList`
  /// and a `CatchPane` in [body] keep their own ends clear of what covers them.
  /// The shell's bottom bar steps aside for the whole thread, whatever stands
  /// at its foot, so a composer is never under it.
  const CatchScreen.thread({
    super.key,
    required CatchTopBar this.topBar,
    required this.body,
  }) : _fixed = true,
       _views = false,
       _panes = false,
       _thread = true,
       titleCard = null,
       dock = null,
       overlay = null,
       floatingAction = null,
       fill = false,
       onRefresh = null,
       _fullBleed = false;

  /// The frame of a `CatchViewScreen`: a fixed body whose views each scroll as
  /// a page does, under the one bar.
  @internal
  const CatchScreen.views({
    super.key,
    required this.topBar,
    required this.body,
    this.dock,
    this.overlay,
    required this._panes,
  }) : _fixed = true,
       _views = true,
       _thread = false,
       titleCard = null,
       floatingAction = null,
       fill = false,
       onRefresh = null,
       _fullBleed = false;

  /// A screen drawn edge to edge with no top bar, no dock and no status
  /// banner: a map, a splash, a welcome. [body] runs under the status bar and
  /// the home indicator and places its own controls clear of them.
  const CatchScreen.fullBleed({super.key, required this.body})
    : topBar = null,
      titleCard = null,
      _views = false,
      _panes = false,
      _thread = false,
      dock = null,
      overlay = null,
      floatingAction = null,
      _fixed = true,
      fill = false,
      onRefresh = null,
      _fullBleed = true;

  final CatchTopBar? topBar;

  /// The page's title with what it has to report, first in its scroll: a
  /// `CatchTitleCard`, or a feature's own widget that draws one. See
  /// `CatchTitleCard` for when a page has one.
  final Widget? titleCard;
  final Widget body;
  final CatchDock? dock;

  /// The page's one floating action, over the end of the body.
  final CatchFloatingAction? floatingAction;

  /// Drawn over the body and the top bar: a sheet scrim, a toast, a spotlight.
  final Widget? overlay;

  /// Lays the scrolled body out at least as tall as the page, so a column in
  /// it can share the height with Expanded and Spacer.
  final bool fill;

  /// Pulling the page down past its start calls this and holds a spinner until
  /// it completes. For a page whose data is fetched once rather than listened
  /// to; null takes no pull.
  final Future<void> Function()? onRefresh;

  final bool _fixed;
  final bool _views;

  /// One of its views is panes side by side, which use the whole window. So
  /// does its bar, and it stays where it is as the view changes.
  final bool _panes;
  final bool _thread;
  final bool _fullBleed;

  /// Whether a conversation inside the screen around [context] has the frame
  /// it needs: a phone's is a [CatchScreen.thread]. In any other frame the
  /// messages stop short of the bar and the shell's own bottom bar covers the
  /// composer. A window with room for panes, and a list outside a screen, take
  /// any.
  @internal
  static bool framesThread(BuildContext context) =>
      (context.findAncestorWidgetOfExactType<CatchScreen>()?._thread ?? true) ||
      CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width) !=
          CatchWindowSize.compact;

  @override
  State<CatchScreen> createState() => _CatchScreenState();
}

class _CatchScreenState extends State<CatchScreen>
    with SingleTickerProviderStateMixin {
  CatchScreenScopeData _data = const CatchScreenScopeData(scrolled: false);

  final CatchScreenCollapse _collapse = CatchScreenCollapse();
  final CatchPaneEdge _paneEdge = CatchPaneEdge();

  /// How many of the page's bodies keep to the reading lane.
  final ValueNotifier<int> _readingBodies = ValueNotifier(0);

  /// A `subject` bar, which lies over the page's hero.
  final GlobalKey _heroBar = GlobalKey();

  /// Moves the title to another view's place; one page never needs it.
  AnimationController? _glide;

  /// The scroll view the title follows.
  BuildContext? _followed;

  /// The shell whose bottom bar steps aside for this screen, if any.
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
    _glide?.dispose();
    _collapse.dispose();
    _paneEdge.dispose();
    super.dispose();
  }

  /// Whether this is an inner page with a bottom bar of its own, a bar dock or
  /// the foot of a thread, which replaces the shell's.
  bool _replacesShellBar(BuildContext context) {
    final topBar = widget.topBar;
    return CatchShellScope.docksOf(context) != null &&
        (widget._thread ||
            widget.dock?.placementOf(context) == CatchDockPlacement.bar) &&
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
    if (notification is! ScrollNotification &&
        notification is! ScrollMetricsNotification) {
      return false;
    }
    runAfterLayout(this, () => _follow(notification));
    return false;
  }

  void _follow(Notification notification) {
    final data = _data.after(notification, context);
    if (data == null) return;
    final (metrics, source) = switch (notification) {
      ScrollNotification(:final metrics, :final context) => (metrics, context),
      ScrollMetricsNotification(:final metrics, :final context) => (
        metrics,
        context,
      ),
      _ => (null, null),
    };
    if (metrics != null && source != null) {
      final reduced =
          CatchRootScope.maybeOf(context)?.reducedMotion ??
          MediaQuery.disableAnimationsOf(context);
      if (_followed != null && _followed != source && !reduced) {
        _collapse.glideFromHere();
        final glide = _glide ??= AnimationController(
          vsync: this,
          duration: CatchMotion.quick,
        )..addListener(() => _collapse.glide = _glide!.value);
        glide.forward(from: 0);
      }
      _followed = source;
      final heroBar = _heroBar.currentContext?.findRenderObject();
      _collapse.follow(
        metrics,
        steps: reduced,
        hidden: heroBar is RenderBox && heroBar.hasSize
            ? heroBar.size.height
            : 0,
      );
    }
    final next = _collapse.headed ? data.withTitled(_collapse.title > 0) : data;
    if (next != _data) setState(() => _data = next);
  }

  /// Whether the frame scrolls the body, or each of its views.
  bool get _scrollsBody => !widget._fixed || widget._views;

  /// Whether the bar lies over the body: every pushed page's on a phone, whose
  /// pieces float, and a tab's where the page scrolls under it.
  bool _barOverBody(BuildContext context) =>
      switch (widget.topBar?.variant) {
        CatchTopBarVariant.tool => true,
        CatchTopBarVariant.tabHome => _scrollsBody,
        _ => false,
      } &&
      CatchTopBar.shapeOf(context) == CatchWindowSize.compact;

  @override
  Widget build(BuildContext context) => CatchShellBarInset(
    keep: !_replacesShellBar(context) && ModalRoute.of(context) is! PopupRoute,
    // A page is one column with its bar and its dock. Panes have their own sides.
    child: LayoutBuilder(
      builder: (context, constraints) => CatchRootScope(
        data: CatchRootScope.dataOn(context, CatchRootScope.groundOf(context))
            .copyWith(
              margin: widget._fullBleed || widget._panes
                  ? null
                  : CatchRootScope.marginFor(constraints.maxWidth),
            ),
        // Below the inset, so the frame reads the room it has.
        child: Builder(
          builder: (context) {
            final tokens = CatchTokens.of(context);
            final topBar = widget.topBar;
            final dock = widget.dock;
            final overlay = widget.overlay;
            final shellInset = CatchTabViewportScope.bottomOverlayInsetOf(
              context,
            );
            final overHero = topBar?.variant == CatchTopBarVariant.subject;
            final underBar = _barOverBody(context);
            final barOver = topBar != null && (overHero || underBar);
            // A body that scrolls itself starts below the bar, but for a thread.
            final belowBar = !_scrollsBody && !widget._thread;
            final fullBleed = widget._fullBleed;
            // Each view has a page of its own, so none speaks for the card.
            final body = CatchReadingLaneScope(
              bodies: _readingBodies,
              reports: !widget._views,
              child: widget.body,
            );
            final Widget scrolled = widget._fixed
                ? body
                : CatchScreenBodyViewport(
                    fill: widget.fill,
                    onRefresh: widget.onRefresh,
                    titleCard: widget.titleCard,
                    // While the dock saves, the page takes no taps and no typing but
                    // scrolls. An open field keeps its words for the next try.
                    child: AbsorbPointer(
                      absorbing: dock?.holdsPage ?? false,
                      child: ExcludeFocus(
                        excluding: dock?.holdsPage ?? false,
                        child: body,
                      ),
                    ),
                  );
            final overBody =
                dock != null &&
                dock.placementOf(context) == CatchDockPlacement.bar;
            // The shell's bar steps aside one frame after this page reports its dock,
            // and comes back as the page leaves. The dock shows only without it.
            final dockShown =
                !_replacesShellBar(context) ||
                !(CatchShellScope.maybeOf(context)?.bottomBarShown ?? false);
            final ground = _data.ground ?? tokens.ground;
            final floatingAction =
                widget.floatingAction?.onPressed == null ||
                    MediaQuery.viewInsetsOf(context).bottom > 0
                ? null
                : widget.floatingAction;
            // The top bar holds what the whole app reports. Without one the page
            // starts with it. It keeps its own slot, so a line that comes or goes
            // never changes the ancestry of the body and its focused fields.
            final statuses = fullBleed || topBar != null
                ? const <CatchBannerStatus>[]
                : CatchBannerStatusScope.of(context);
            final frame = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (topBar != null && !barOver) topBar,
                Expanded(
                  child: CustomMultiChildLayout(
                    delegate: CatchScreenFrameLayout(
                      overBody: overBody,
                      clearance:
                          CatchTabViewportScope.scrollTerminalClearanceOf(
                            context,
                          ),
                    ),
                    children: [
                      LayoutId(
                        id: CatchScreenPlacement.body,
                        // The dock and the floating action lay out first, so the body
                        // knows how much of its end is covered in the same frame.
                        child: Semantics(
                          container: floatingAction != null || barOver,
                          explicitChildNodes: floatingAction != null || barOver,
                          sortKey: floatingAction == null && !barOver
                              ? null
                              : CatchScreenPlacement.body.readingOrder,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final coveredTop =
                                  constraints is CatchScreenBodyConstraints
                                  ? constraints.coveredTop
                                  : 0.0;
                              final listened =
                                  NotificationListener<Notification>(
                                    onNotification: _handleScroll,
                                    child: CatchBannerStatusScope.drawn(
                                      context,
                                      child: CatchScreenBodyInset(
                                        covered:
                                            constraints
                                                is CatchScreenBodyConstraints
                                            ? constraints.covered
                                            : null,
                                        coveredTop: underBar && !belowBar
                                            ? coveredTop
                                            : 0,
                                        heroTop: overHero ? coveredTop : null,
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                            top: underBar && belowBar
                                                ? coveredTop
                                                : 0,
                                          ),
                                          child: scrolled,
                                        ),
                                      ),
                                    ),
                                  );
                              return fullBleed
                                  ? listened
                                  : SafeArea(
                                      top: topBar == null,
                                      bottom: false,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (statuses.isNotEmpty)
                                            Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal:
                                                    CatchRootScope.gutterOf(
                                                      context,
                                                    ),
                                                vertical: CatchSpacing.s2,
                                              ),
                                              child: CatchBanner.statuses(
                                                statuses: statuses,
                                              ),
                                            ),
                                          Expanded(child: listened),
                                        ],
                                      ),
                                    );
                            },
                          ),
                        ),
                      ),
                      if (dock != null)
                        LayoutId(
                          id: CatchScreenPlacement.dock,
                          child: Semantics(
                            container: floatingAction != null || barOver,
                            explicitChildNodes:
                                floatingAction != null || barOver,
                            sortKey: floatingAction == null && !barOver
                                ? null
                                : CatchScreenPlacement.dock.readingOrder,
                            child: Visibility.maintain(
                              visible: dockShown,
                              child: Stack(
                                children: [
                                  if (overBody) ...[
                                    // Solid ground from the bar down through the shell's
                                    // bar and the device inset. It takes the taps meant
                                    // for content it hides.
                                    Positioned.fill(
                                      key: const ValueKey<String>(
                                        'catch_screen.ground',
                                      ),
                                      top: CatchDockTokens.fadeExtent,
                                      child: ColoredBox(color: ground),
                                    ),
                                    // The fade laps the solid ground, so no seam shows
                                    // between them.
                                    Positioned(
                                      key: const ValueKey<String>(
                                        'catch_screen.fade',
                                      ),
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
                                                    (CatchDockTokens
                                                            .fadeExtent +
                                                        CatchDockTokens
                                                            .solidLead),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  Padding(
                                    key: const ValueKey<String>(
                                      'catch_screen.dock',
                                    ),
                                    padding: EdgeInsets.only(
                                      top: overBody
                                          ? CatchDockTokens.fadeExtent
                                          : 0,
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
                        ),
                      if (floatingAction != null)
                        LayoutId(
                          id: CatchScreenPlacement.floatingAction,
                          child: Semantics(
                            container: true,
                            sortKey: CatchScreenPlacement
                                .floatingAction
                                .readingOrder,
                            child: floatingAction,
                          ),
                        ),
                      // Over the body, so the page scrolls under it, and first for a
                      // screen reader.
                      if (barOver)
                        LayoutId(
                          id: CatchScreenPlacement.topBar,
                          child: Semantics(
                            container: true,
                            explicitChildNodes: true,
                            sortKey: CatchScreenPlacement.topBar.readingOrder,
                            child: KeyedSubtree(
                              key: overHero ? _heroBar : null,
                              child: topBar,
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
                  child: CatchPaneEdgeScope(
                    edge: _paneEdge,
                    child: CatchReadingLaneScope(
                      bodies: _readingBodies,
                      child: CatchScreenTitleScope(
                        data: CatchScreenTitle(
                          collapse: _collapse,
                          overBody: underBar,
                          carded: widget.titleCard != null,
                          settled: !_scrollsBody,
                          title: topBar?.title,
                          kicker: topBar?.kicker,
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(child: frame),
                            if (overlay != null)
                              Positioned.fill(
                                child: CatchOverlayScope(child: overlay),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
