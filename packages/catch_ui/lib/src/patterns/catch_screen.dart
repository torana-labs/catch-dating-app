import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner.dart';
import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:catch_ui/src/components/catch_banner_status_scope.dart';
import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_floating_action.dart';
import 'package:catch_ui/src/components/catch_top_bar.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_app_shell.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:catch_ui/src/patterns/catch_screen_body_viewport.dart';
import 'package:catch_ui/src/patterns/catch_screen_title_scope.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:flutter/foundation.dart' show internal, precisionErrorTolerance;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show OrdinalSortKey;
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
/// Every other bar stays as it is: a step, a live console and a body that owns
/// its scrolling ([CatchScreen.fixed]) keep a fixed bar above the body, and a
/// `subject` bar lies over its hero. Medium and expanded windows keep one 56 px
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
       _fullBleed = false;

  /// A body that fills the frame and owns its scrolling: a message list, a
  /// map, a pane layout. The screen still listens to its scroll.
  const CatchScreen.fixed({
    super.key,
    this.topBar,
    required this.body,
    this.dock,
    this.floatingAction,
    this.overlay,
  }) : _fixed = true,
       _views = false,
       titleCard = null,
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
  }) : _fixed = true,
       _views = true,
       titleCard = null,
       floatingAction = null,
       fill = false,
       onRefresh = null,
       _fullBleed = false;

  /// A screen drawn edge to edge with no top bar, no dock and no status
  /// banner: a map, a splash, a welcome. [body] runs under the status bar and
  /// the home indicator and places its own controls clear of them.
  const CatchScreen.fullBleed({super.key, required this.body, this.overlay})
    : topBar = null,
      titleCard = null,
      _views = false,
      dock = null,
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
  final bool _fullBleed;

  @override
  State<CatchScreen> createState() => _CatchScreenState();
}

class _CatchScreenState extends State<CatchScreen>
    with SingleTickerProviderStateMixin {
  CatchScreenScopeData _data = const CatchScreenScopeData(scrolled: false);

  final CatchScreenCollapse _collapse = CatchScreenCollapse();

  /// A `subject` bar, which lies over the page's hero.
  final GlobalKey _heroBar = GlobalKey();

  /// Moves the title to another view's place; one page never needs it.
  AnimationController? _glide;

  /// The scroll view the title follows.
  BuildContext? _followed;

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
    _glide?.dispose();
    _collapse.dispose();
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
  ///
  /// A page whose content changed can move its own offset while it lays out,
  /// when nothing may rebuild; the bar then follows in the next frame.
  bool _handleScroll(Notification notification) {
    if (notification is! ScrollNotification &&
        notification is! ScrollMetricsNotification) {
      return false;
    }
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (mounted) _follow(notification);
      });
    } else {
      _follow(notification);
    }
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

  /// Whether the page scrolls under its bar: a tab's or a pushed page's bar on
  /// a phone, where the frame scrolls the page.
  bool _scrollsUnderBar(BuildContext context) =>
      (!widget._fixed || widget._views) &&
      switch (widget.topBar?.variant) {
        CatchTopBarVariant.tabHome || CatchTopBarVariant.tool => true,
        _ => false,
      } &&
      CatchTopBar.shapeOf(context) == CatchWindowSize.compact;

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    final topBar = widget.topBar;
    final dock = widget.dock;
    final overlay = widget.overlay;
    final shellInset = CatchTabViewportScope.bottomOverlayInsetOf(context);
    final overHero = topBar?.variant == CatchTopBarVariant.subject;
    final underBar = _scrollsUnderBar(context);
    final fullBleed = widget._fullBleed;
    final Widget scrolled = widget._fixed
        ? widget.body
        : CatchScreenBodyViewport(
            fill: widget.fill,
            onRefresh: widget.onRefresh,
            titleCard: widget.titleCard,
            child: widget.body,
          );
    final overBody =
        dock != null && dock.placementOf(context) == CatchDockPlacement.bar;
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
        if (topBar != null && !overHero && !underBar) topBar,
        Expanded(
          child: CustomMultiChildLayout(
            delegate: _DockLayout(
              overBody: overBody,
              clearance: CatchTabViewportScope.scrollTerminalClearanceOf(
                context,
              ),
            ),
            children: [
              LayoutId(
                id: _DockSlot.body,
                // The dock and the floating action lay out first, so the body
                // knows how much of its end is covered in the same frame.
                child: Semantics(
                  container: floatingAction != null || underBar,
                  sortKey: floatingAction == null && !underBar
                      ? null
                      : _DockSlot.body.readingOrder,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final listened = NotificationListener<Notification>(
                        onNotification: _handleScroll,
                        child: CatchBannerStatusScope(
                          statuses: const [],
                          child: CatchScreenBodyInset(
                            covered: constraints is _CoveredBodyConstraints
                                ? constraints.covered
                                : null,
                            coveredTop: constraints is _CoveredBodyConstraints
                                ? constraints.coveredTop
                                : 0,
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
                                        if (!overHero && !underBar) banner,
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
                                children: [
                                  KeyedSubtree(key: _heroBar, child: topBar),
                                  banner,
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (dock != null)
                LayoutId(
                  id: _DockSlot.dock,
                  child: Semantics(
                    container: floatingAction != null || underBar,
                    sortKey: floatingAction == null && !underBar
                        ? null
                        : _DockSlot.dock.readingOrder,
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
                ),
              if (floatingAction != null)
                LayoutId(
                  id: _DockSlot.floatingAction,
                  child: Semantics(
                    container: true,
                    sortKey: _DockSlot.floatingAction.readingOrder,
                    child: floatingAction,
                  ),
                ),
              // Over the body, so the page scrolls under it, and first for a
              // screen reader.
              if (topBar != null && underBar)
                LayoutId(
                  id: _DockSlot.topBar,
                  child: Semantics(
                    container: true,
                    sortKey: _DockSlot.topBar.readingOrder,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [topBar, banner],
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
          child: CatchScreenTitleScope(
            data: CatchScreenTitle(
              collapse: _collapse,
              overBody: underBar,
              carded: widget.titleCard != null,
              title: topBar?.title,
              kicker: topBar?.kicker,
            ),
            child: Stack(
              children: [
                Positioned.fill(child: frame),
                if (overlay != null) Positioned.fill(child: overlay),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The parts of the frame, in the order a screen reader reads them. The top
/// bar is one only where the page scrolls under it.
enum _DockSlot {
  topBar,
  body,
  floatingAction,
  dock;

  /// Sorts the parts while one lies over another; otherwise the platform's own
  /// order stands.
  OrdinalSortKey get readingOrder => OrdinalSortKey(index.toDouble());
}

/// Lays the top bar, the dock and the floating action out first, then the body:
/// the whole frame for a dock over the body, and the space above it for a dock
/// below. A top bar here always lies over the body.
class _DockLayout extends MultiChildLayoutDelegate {
  _DockLayout({required this.overBody, required this.clearance});

  final bool overBody;

  /// What the shell's bar or the device covers when there is no dock.
  final double clearance;

  @override
  void performLayout(Size size) {
    var coveredTop = 0.0;
    if (hasChild(_DockSlot.topBar)) {
      coveredTop = layoutChild(
        _DockSlot.topBar,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: size.height,
        ),
      ).height;
      positionChild(_DockSlot.topBar, Offset.zero);
    }

    final hasDock = hasChild(_DockSlot.dock);
    final dock = hasDock
        ? layoutChild(
            _DockSlot.dock,
            BoxConstraints(
              minWidth: size.width,
              maxWidth: size.width,
              maxHeight: size.height,
            ),
          )
        : Size.zero;
    final top = size.height - dock.height;
    if (hasDock) positionChild(_DockSlot.dock, Offset(0, top));

    var actionExtent = 0.0;
    if (hasChild(_DockSlot.floatingAction)) {
      final action = layoutChild(
        _DockSlot.floatingAction,
        BoxConstraints(
          maxWidth: math.max(
            0,
            size.width - CatchLayout.pageBodyHorizontalGutters,
          ),
          maxHeight: size.height,
        ),
      );
      actionExtent = action.height + CatchComponentLayout.floatingActionGap;
      positionChild(
        _DockSlot.floatingAction,
        Offset(
          (size.width - action.width) / 2,
          (hasDock ? top : size.height - clearance) - actionExtent,
        ),
      );
    }

    final bodySize = overBody ? size : Size(size.width, top);
    layoutChild(
      _DockSlot.body,
      _CoveredBodyConstraints(
        size: bodySize,
        coveredTop: coveredTop,
        covered: hasDock || actionExtent > 0
            ? actionExtent +
                  (!hasDock
                      ? clearance
                      : overBody
                      ? dock.height
                      : 0)
            : null,
      ),
    );
    positionChild(_DockSlot.body, Offset.zero);
  }

  @override
  bool shouldRelayout(_DockLayout oldDelegate) =>
      overBody != oldDelegate.overBody || clearance != oldDelegate.clearance;
}

/// The size of a body, and how much of its start the top bar covers and of its
/// end the dock and the floating action do; null without either.
class _CoveredBodyConstraints extends BoxConstraints {
  _CoveredBodyConstraints({
    required Size size,
    required this.coveredTop,
    required this.covered,
  }) : super.tight(size);

  final double coveredTop;
  final double? covered;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is _CoveredBodyConstraints &&
      other.coveredTop == coveredTop &&
      other.covered == covered;

  @override
  int get hashCode => Object.hash(super.hashCode, coveredTop, covered);
}
