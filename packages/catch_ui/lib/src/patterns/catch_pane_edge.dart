// catch_ui: internal
import 'package:catch_ui/src/foundations/catch_after_layout.dart';
import 'package:flutter/widgets.dart';

/// Where the words of a screen's first pane start, from its start edge. Null
/// on a page of one pane. Its top bar starts there too, so a list beside its
/// detail has one left edge with its title.
class CatchPaneEdge extends ValueNotifier<double?> {
  CatchPaneEdge() : super(null);

  Object? _pane;

  void _leave(Object pane) {
    // Another first pane may have taken its place, or the screen is gone.
    if (identical(_pane, pane)) value = null;
  }

  @override
  void dispose() {
    _pane = null;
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

  static double? startOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CatchPaneEdgeScope>()
      ?.notifier
      ?.value;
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
    _edge = context
        .getInheritedWidgetOfExactType<CatchPaneEdgeScope>()
        ?.notifier;
    // The panes are built once the bar has been.
    runAfterLayout(this, () {
      _edge
        ?.._pane = this
        ..value = widget.start;
    });
  }

  @override
  void dispose() {
    final edge = _edge;
    WidgetsBinding.instance.addPostFrameCallback((_) => edge?._leave(this));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
