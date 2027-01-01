import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_field_visibility_scope.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/components/catch_page_tab_bar.dart';
import 'package:catch_ui/src/components/catch_top_bar.dart';
import 'package:catch_ui/src/components/catch_top_bar_parts.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_page_tabs_scope.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/patterns/catch_screen_body_viewport.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// One view of a [CatchViewScreen]: its name in the switcher, its body and
/// the header actions that belong to it.
@immutable
class CatchScreenView<V> {
  const CatchScreenView({
    required this.value,
    required this.label,
    required this.body,
    this.count,
    this.button,
    this.actions = const <Widget>[],
    this.dock,
  }) : fixed = false;

  /// A view whose body fills the frame and owns its scrolling, as
  /// [CatchScreen.fixed] holds one.
  const CatchScreenView.fixed({
    required this.value,
    required this.label,
    required this.body,
    this.count,
    this.button,
    this.actions = const <Widget>[],
    this.dock,
  }) : fixed = true;

  /// The view's value, as the route names it.
  final V value;

  /// The view's name in the switcher.
  final String label;

  /// A count after the label, such as unread messages.
  final int? count;

  /// The view's content. The screen keeps it alive once shown, so its
  /// filters, search and scroll position survive a switch.
  final Widget body;

  /// This view's labelled button in the top bar, in place of the screen's
  /// own; the bar sizes it. A screen and its view never both set one.
  final CatchTopBarAction? button;

  /// Header icon actions and menus for this view, after the screen's own.
  final List<Widget> actions;
  final CatchDock? dock;

  /// Whether [body] owns its scrolling, as [CatchScreenView.fixed] sets;
  /// otherwise the frame scrolls it.
  final bool fixed;
}

/// A screen with two to five peer views of one thing: People, Messages and
/// Forms; Upcoming, Drafts and Past.
///
/// It is the only way to switch views. It owns one header (the screen's
/// [topBar], with each view's actions after its own), one switcher in the
/// header's [CatchTopBar.navigation] slot, so it stays put and the scroll
/// hairline paints under it, and one body per view. The caller owns
/// [selected] and keeps the view in its link through its `RouteView` and
/// `switchRouteView` (`catch_platform/routing/route_view.dart`), so a switch
/// never navigates.
///
/// On a compact window the bodies sit side by side under a header that stays
/// put. A sideways drag on the body moves to a neighboring view and the
/// switcher's pill follows the finger; [onSelected] is called once, when the
/// body settles on a different view. When [selected] changes, the body slides
/// to that view, straight past any between; with reduced motion it switches
/// at once. Anything in a view with a sideways drag of its own keeps it. On a
/// page that can be swiped back, a drag from the leading edge is the page's
/// back swipe on every view and never moves the body. Medium and expanded
/// windows have no swipe and switch at once.
///
/// On a phone each view scrolls under the header, and the screen's title starts
/// large and shrinks into it, as on any other page. A switch to a view that is
/// scrolled differently moves the title to that view's place.
///
/// The header's button, actions, dock and scroll hairline belong to
/// [selected], so they change with it and not during a drag. A view builds
/// when it first comes on screen and stays alive after, with its own primary
/// scroll controller. Off screen its tickers are off and focus skips it.
///
/// Moving to a different thing (a person, a form, a conversation) is a
/// drill-down: it pushes a page and never goes through a view.
class CatchViewScreen<V> extends StatefulWidget {
  const CatchViewScreen({
    super.key,
    required this.topBar,
    required this.views,
    required this.selected,
    required this.onSelected,
    required this.label,
    this.overlay,
  }) : assert(views.length >= 2 && views.length <= 5);

  /// The header every view shares: its title and kicker never change with
  /// the view.
  final CatchTopBar topBar;
  final List<CatchScreenView<V>> views;

  /// The view on screen. Unknown values show the first view.
  final V selected;

  /// A switcher press, or a swipe that settled on another view. The caller
  /// writes the value into the route.
  final ValueChanged<V> onSelected;

  /// The switcher's screen-reader label, such as "People views".
  final String label;
  final Widget? overlay;

  @override
  State<CatchViewScreen<V>> createState() => _CatchViewScreenState<V>();
}

class _CatchViewScreenState<V> extends State<CatchViewScreen<V>> {
  final Map<V, ScrollController> _controllers = <V, ScrollController>{};

  /// Each view's last vertical scroll report, for the header's hairline.
  final Map<V, (ScrollMetrics, BuildContext)> _scrolls =
      <V, (ScrollMetrics, BuildContext)>{};

  // The link names the opening view, so no page is restored from storage.
  late final PageController _pager = PageController(
    initialPage: _index,
    keepPage: false,
  )..addListener(_track);

  /// Where the body is between the views: 0.5 is halfway from the first to
  /// the second. Only the switcher's pill listens.
  late final ValueNotifier<double> _position = ValueNotifier<double>(
    _index.toDouble(),
  );

  /// The views at least partly on screen.
  late final ValueNotifier<Set<int>> _onScreen = ValueNotifier<Set<int>>({
    _index,
  });

  /// The slide or jump under way because [CatchViewScreen.selected] changed;
  /// it never reports a view and no drag interrupts it.
  _Move? _move;

  /// The view a swipe asked for, until the caller selects it.
  int? _asked;

  ScrollHoldController? _hold;
  Drag? _drag;

  int get _index => _indexIn(widget);

  int _indexIn(CatchViewScreen<V> screen) =>
      math.max(0, screen.views.indexWhere((v) => v.value == screen.selected));

  bool get _compact =>
      CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;

  ScrollController _controllerFor(V value) =>
      _controllers.putIfAbsent(value, ScrollController.new);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A window that grows takes the swipe away, finger down or not.
    if (!_compact) _dragCancel();
  }

  @override
  void didUpdateWidget(covariant CatchViewScreen<V> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = _index;
    final switched = oldWidget.selected != widget.selected;
    if (switched) {
      // A view shown again reports its own scroll, so the header's hairline
      // follows the view on screen rather than the one left behind.
      WidgetsBinding.instance.addPostFrameCallback((_) => _announceScroll());
    }
    if (!switched && index == _indexIn(oldWidget)) return;
    final asked = _asked;
    _asked = null;
    // The caller took the view a swipe settled on: the body is there already.
    if (switched && index == asked) return;
    _moveTo(
      index,
      slide:
          switched &&
          _compact &&
          !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
          TickerMode.getValuesNotifier(context).value.enabled,
    );
  }

  /// Brings the view at [target] on screen, without reporting it.
  void _moveTo(int target, {required bool slide}) {
    if (!_pager.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pager.hasClients) _moveTo(_index, slide: false);
      });
      return;
    }
    if (_move case final interrupted?) {
      // Its views may be out of order, so it lands before the next one.
      _move = _Move(interrupted.to);
      _pager.jumpToPage(interrupted.to);
    }
    final from = _position.value;
    if (!slide || from == target) {
      _move = _Move(target);
      _pager.jumpToPage(target);
      _move = null;
      _track();
      return;
    }
    // Past a neighbor, the view being left stands beside the target for the
    // slide, so the views between are neither built nor seen.
    final far = (target - from).abs() > 1;
    final beside = target > from ? target - 1 : target + 1;
    final move = _Move(target, from: far ? from.round() : null, beside: beside);
    _move = move;
    if (far) _pager.jumpToPage(beside);
    _track();
    _pager
        .animateToPage(
          target,
          duration: GeneratedCatchDurationTokens.standard,
          curve: GeneratedCatchEasingTokens.standard,
        )
        .whenComplete(() {
          if (!mounted || !identical(_move, move)) return;
          setState(() => _move = null);
          _track();
        });
  }

  /// Follows the pager: the switcher's pill and which views run.
  void _track() {
    if (!_pager.hasClients || !_pager.position.hasContentDimensions) return;
    final page = _pager.page!;
    final move = _move;
    final from = move?.from;
    _position.value = from == null
        ? page
        : from + (move!.to - from) * (1 - (move.to - page).abs());
    final onScreen = {
      for (final slot in {page.floor(), page.ceil()})
        move?.viewAt(slot) ?? slot,
      ?move?.to,
    };
    if (!setEquals(onScreen, _onScreen.value)) _onScreen.value = onScreen;
  }

  /// Reports the view a swipe came to rest on.
  void _settle() {
    if (!mounted || _move != null || !_pager.hasClients) return;
    final page = _pager.page;
    // A finger can catch the body between two views; it settles later.
    if (page == null || page != page.roundToDouble()) return;
    final at = page.round();
    if (at == _index) {
      _asked = null;
    } else if (at != _asked) {
      _asked = at;
      widget.onSelected(widget.views[at].value);
    }
  }

  bool _handlePagerNotification(Notification notification) {
    if (notification is ScrollEndNotification) {
      // A resized window can end a swipe during layout.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _settle());
      } else {
        _settle();
      }
    }
    return notification is ViewportNotificationMixin;
  }

  /// Passes the selected view's scrolling on to the frame from [frame], above
  /// the pager, so it counts as the frame's own body scroll. The frame hears
  /// nothing from the other views.
  bool _handleViewNotification(
    V value,
    Notification notification,
    BuildContext frame,
  ) {
    if (notification is! ViewportNotificationMixin) return false;
    final (metrics, source) = switch (notification) {
      ScrollNotification(depth: 0, :final metrics, :final context) => (
        metrics,
        context,
      ),
      ScrollMetricsNotification(depth: 0, :final metrics, :final context) => (
        metrics,
        context,
      ),
      _ => (null, null),
    };
    if (metrics != null && metrics.axis == Axis.vertical && source != null) {
      _scrolls[value] = (metrics, source);
    }
    if (value == widget.views[_index].value) notification.dispatch(frame);
    return true;
  }

  void _announceScroll() {
    if (!mounted) return;
    if (_scrolls[widget.views[_index].value] case (
      final metrics,
      final source,
    ) when source.mounted) {
      ScrollMetricsNotification(
        metrics: metrics,
        context: source,
      ).dispatch(source);
    }
  }

  /// Whether a finger landing at [event] may move the body: not during a
  /// slide, and not on the strip where [route]'s back swipe starts, which is
  /// as wide as the platform's own.
  bool _mayDrag(
    PointerEvent event,
    BuildContext body,
    ModalRoute<Object?>? route,
  ) {
    if (_move != null) return false;
    if (route == null || !route.popGestureEnabled) return true;
    final padding = MediaQuery.paddingOf(body);
    final x = event.localPosition.dx;
    return switch (Directionality.of(body)) {
      TextDirection.ltr => x >= math.max(padding.left, _backSwipeWidth),
      TextDirection.rtl =>
        x < body.size!.width - math.max(padding.right, _backSwipeWidth),
    };
  }

  static const double _backSwipeWidth = CatchSpacing.s5;

  void _dragDown(DragDownDetails details) =>
      _hold = _pager.position.hold(() => _hold = null);

  void _dragStart(DragStartDetails details) =>
      _drag = _pager.position.drag(details, () => _drag = null);

  void _dragCancel() {
    _hold?.cancel();
    _drag?.cancel();
  }

  Map<Type, GestureRecognizerFactory> _gestures(BuildContext body) {
    final route = ModalRoute.of(body);
    final behavior = ScrollConfiguration.of(body);
    return {
      _ViewDragRecognizer:
          GestureRecognizerFactoryWithHandlers<_ViewDragRecognizer>(
            _ViewDragRecognizer.new,
            (recognizer) => recognizer
              ..mayDrag = ((event) => _mayDrag(event, body, route))
              ..onDown = _dragDown
              ..onStart = _dragStart
              ..onUpdate = ((details) => _drag?.update(details))
              ..onEnd = ((details) => _drag?.end(details))
              ..onCancel = _dragCancel
              ..velocityTrackerBuilder = behavior.velocityTrackerBuilder(body)
              ..multitouchDragStrategy = behavior.getMultitouchDragStrategy(
                body,
              )
              ..gestureSettings = MediaQuery.maybeGestureSettingsOf(body)
              ..supportedDevices = behavior.dragDevices,
          ),
    };
  }

  @override
  void dispose() {
    _pager.dispose();
    _position.dispose();
    _onScreen.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.views[_index];
    final compact = _compact;
    final topBar = widget.topBar;
    assert(
      current.button == null || topBar.button == null,
      'A top bar holds one button: set it on the screen or on its view.',
    );
    final switcher = CatchPageTabBar<V>.segmented(
      key: const ValueKey<String>('catch_view_screen.switcher'),
      selected: current.value,
      label: widget.label,
      position: compact ? _position : null,
      options: [
        for (final view in widget.views)
          CatchOption<V>(
            value: view.value,
            label: view.label,
            count: view.count,
          ),
      ],
      onChanged: (value) {
        if (value != current.value) widget.onSelected(value);
      },
    );

    // The frame holds the views; each view decides whether the frame scrolls
    // it.
    return CatchScreen.views(
      key: const ValueKey<String>('catch_view_screen'),
      topBar: CatchTopBar(
        key: topBar.key,
        variant: topBar.variant,
        title: topBar.title,
        subBrand: topBar.subBrand,
        kicker: topBar.kicker,
        status: topBar.status,
        back: topBar.back,
        action: topBar.action,
        button: current.button ?? topBar.button,
        actions: [...topBar.actions, ...current.actions],
        step: topBar.step,
        live: topBar.live,
        search: topBar.search,
        // As wide as its views need on a wide window, from the page's edge.
        navigation: compact
            ? switcher
            : Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: widget.views.length * CatchLayout.viewTabMaxWidth,
                  ),
                  child: switcher,
                ),
              ),
      ),
      dock: current.dock,
      overlay: widget.overlay,
      body: Builder(
        builder: (body) => RawGestureDetector(
          // Screen readers switch views with the switcher.
          excludeFromSemantics: true,
          gestures: compact ? _gestures(body) : const {},
          child: NotificationListener<Notification>(
            onNotification: _handlePagerNotification,
            child: PageView.custom(
              controller: _pager,
              // The page's own drag would swallow the route's back swipe, so
              // the recognizer above drives the position.
              physics: const NeverScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              childrenDelegate: SliverChildListDelegate(
                // Each view below states its own; none is an item of a list.
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: false,
                addSemanticIndexes: false,
                [
                  for (var slot = 0; slot < widget.views.length; slot++)
                    if (_move?.viewAt(slot) ?? slot case final at)
                      if (widget.views[at] case final view)
                        KeepAlive(
                          key: ValueKey<Object?>(view.value),
                          keepAlive: true,
                          child: RepaintBoundary(
                            child: ValueListenableBuilder<Set<int>>(
                              valueListenable: _onScreen,
                              // Off screen a view keeps its state but runs
                              // nothing and takes no focus.
                              builder: (context, onScreen, child) =>
                                  ExcludeFocus(
                                    excluding: !onScreen.contains(at),
                                    child: TickerMode(
                                      enabled: onScreen.contains(at),
                                      child: child!,
                                    ),
                                  ),
                              child: NotificationListener<Notification>(
                                onNotification: (notification) =>
                                    _handleViewNotification(
                                      view.value,
                                      notification,
                                      body,
                                    ),
                                child: PrimaryScrollController(
                                  controller: _controllerFor(view.value),
                                  // The frame scrolls a view unless the view owns
                                  // its scrolling.
                                  child: CatchPageTabsScope(
                                    child: view.fixed
                                        // It scrolls itself, so it starts
                                        // below the bar.
                                        ? Padding(
                                            padding: EdgeInsets.only(
                                              top:
                                                  CatchFieldVisibilityScope.topObstructionOf(
                                                    body,
                                                  ),
                                            ),
                                            child: view.body,
                                          )
                                        : CatchScreenBodyViewport(
                                            child: view.body,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A move of the body to the view at [to]. When [from] is set the two are not
/// neighbors, and the view at [from] changes places with the one [beside] the
/// target until the move ends.
@immutable
class _Move {
  const _Move(this.to, {this.from, this.beside});

  final int to;
  final int? from;
  final int? beside;

  /// The view standing at [slot] during the move.
  int viewAt(int slot) {
    if (from == null) return slot;
    if (slot == beside) return from!;
    return slot == from ? beside! : slot;
  }
}

/// A sideways drag that can turn a finger away as it lands, so another
/// recognizer has it to itself.
class _ViewDragRecognizer extends HorizontalDragGestureRecognizer {
  bool Function(PointerEvent event)? mayDrag;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      (mayDrag?.call(event) ?? true) && super.isPointerAllowed(event);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      (mayDrag?.call(event) ?? true) && super.isPointerPanZoomAllowed(event);
}
