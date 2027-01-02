// catch_ui: internal
import 'package:catch_ui/src/foundations/catch_after_layout.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:flutter/widgets.dart';

/// Where the words of a screen's first pane start, from its start edge. Null
/// on a page of one pane. Its top bar starts there too, so a list beside its
/// detail has one left edge with its title.
class CatchPaneEdge extends ValueNotifier<double?> {
  CatchPaneEdge() : super(null);

  /// The first panes on show. Two are while one view slides over another.
  final _panes = <Object, double>{};

  void _set(Object pane, double? start) {
    start == null ? _panes.remove(pane) : _panes[pane] = start;
    if (!_gone) value = _panes.values.lastOrNull;
  }

  bool _gone = false;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// The [CatchPaneEdge] of the screen around a top bar and its panes.
class CatchPaneEdgeScope extends InheritedNotifier<CatchPaneEdge> {
  const CatchPaneEdgeScope({
    super.key,
    required CatchPaneEdge edge,
    required super.child,
  }) : super(notifier: edge);

  /// The sides of a screen's top bar: its page's, or over panes the first
  /// one's start and the window's own side, because they run all its width.
  static ({double start, double end}) sidesOf(BuildContext context) {
    final start = context
        .dependOnInheritedWidgetOfExactType<CatchPaneEdgeScope>()
        ?.notifier
        ?.value;
    final end = start == null
        ? CatchRootScope.gutterOf(context)
        : CatchRootScope.gutterFor(CatchRootScope.paneClassOf(context));
    return (start: start ?? end, end: end);
  }
}

/// Marks [child] as its screen's first pane, whose words start at [start].
class CatchPaneEdgeViewport extends StatefulWidget {
  const CatchPaneEdgeViewport({
    super.key,
    required this.start,
    required this.child,
  });

  final double start;
  final Widget child;

  @override
  State<CatchPaneEdgeViewport> createState() => _CatchPaneEdgeViewportState();
}

class _CatchPaneEdgeViewportState extends State<CatchPaneEdgeViewport> {
  CatchPaneEdge? _edge;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screen = context
        .getElementForInheritedWidgetOfExactType<CatchPaneEdgeScope>();
    _edge = (screen?.widget as CatchPaneEdgeScope?)?.notifier;
    // A view kept alive behind another has no say. Behind another tab the
    // whole screen stays as it was.
    final behind =
        !TickerMode.valuesOf(context).enabled &&
        screen != null &&
        TickerMode.getValuesNotifier(screen).value.enabled;
    final start = behind ? null : widget.start;
    // The bar is built by now, so it hears this after the layout.
    runAfterLayout(this, () => _edge?._set(this, start));
  }

  @override
  void dispose() {
    final edge = _edge;
    WidgetsBinding.instance.addPostFrameCallback((_) => edge?._set(this, null));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
