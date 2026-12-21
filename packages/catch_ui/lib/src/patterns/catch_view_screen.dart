import 'package:catch_ui/src/components/catch_dock.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/components/catch_page_tab_bar.dart';
import 'package:catch_ui/src/components/catch_top_bar.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/patterns/catch_screen_body_viewport.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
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
  final CatchTopBarButton? button;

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
/// hairline paints under it, and one body per view. Switching only changes [selected]:
/// the caller keeps the view in its link through its `RouteView` and
/// `switchRouteView` (`catch_platform/routing/route_view.dart`), so a switch
/// never navigates, never slides and never rebuilds the header.
/// Views already shown stay alive, offstage, with their tickers off.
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

  /// A switcher press. The caller writes the value into the route.
  final ValueChanged<V> onSelected;

  /// The switcher's screen-reader label, such as "People views".
  final String label;
  final Widget? overlay;

  @override
  State<CatchViewScreen<V>> createState() => _CatchViewScreenState<V>();
}

class _CatchViewScreenState<V> extends State<CatchViewScreen<V>> {
  final Set<V> _shown = <V>{};
  final Map<V, ScrollController> _controllers = <V, ScrollController>{};

  int get _index {
    final index = widget.views.indexWhere(
      (view) => view.value == widget.selected,
    );
    return index < 0 ? 0 : index;
  }

  ScrollController _controllerFor(V value) =>
      _controllers.putIfAbsent(value, ScrollController.new);

  @override
  void didUpdateWidget(covariant CatchViewScreen<V> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      // A view shown again reports its own scroll, so the header's hairline
      // follows the view on screen rather than the one left behind.
      WidgetsBinding.instance.addPostFrameCallback((_) => _announceScroll());
    }
  }

  void _announceScroll() {
    if (!mounted) return;
    final controller = _controllers[widget.views[_index].value];
    if (controller == null || !controller.hasClients) return;
    final position = controller.position;
    final source = position.context.notificationContext;
    if (source == null || !source.mounted) return;
    ScrollMetricsNotification(
      metrics: position.copyWith(),
      context: source,
    ).dispatch(source);
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    final current = widget.views[index];
    _shown.add(current.value);
    final topBar = widget.topBar;
    assert(
      current.button == null || topBar.button == null,
      'A top bar holds one button: set it on the screen or on its view.',
    );
    final clearance = CatchTabViewportScope.scrollTerminalClearanceOf(context);
    final switcher = CatchPageTabBar<V>.segmented(
      key: const ValueKey<String>('catch_view_screen.switcher'),
      selected: current.value,
      label: widget.label,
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

    // The frame holds the views; each view decides below whether the frame
    // scrolls it.
    return CatchScreen.fixed(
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
        navigation: switcher,
      ),
      dock: current.dock,
      overlay: widget.overlay,
      body: IndexedStack(
        index: index,
        sizing: StackFit.expand,
        children: [
          for (final (at, view) in widget.views.indexed)
            TickerMode(
              key: ValueKey<Object?>(view.value),
              // Offstage views keep their state but run nothing, and
              // the screen ignores their scrolling.
              enabled: at == index,
              child: !_shown.contains(view.value)
                  ? const SizedBox.shrink()
                  : PrimaryScrollController(
                      controller: _controllerFor(view.value),
                      // The frame scrolls a view unless the view owns its
                      // scrolling. Beside a dock it has nothing to clear:
                      // the frame marks the body unobstructed.
                      child: view.fixed
                          ? view.body
                          : CatchScreenBodyViewport(
                              clearance: view.dock == null ? clearance : 0,
                              child: view.body,
                            ),
                    ),
            ),
        ],
      ),
    );
  }
}
