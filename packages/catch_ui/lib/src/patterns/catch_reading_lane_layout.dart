// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';

/// Tells a screen's title card and dock whether its page keeps to the reading
/// lane, so the three stand in one column on a wide window.
///
/// [bodies] counts the page's reading bodies. Only a body under a scope that
/// [reports] counts: one beside another in a pane speaks for its pane alone.
class CatchReadingLaneScope extends InheritedNotifier<ValueNotifier<int>> {
  const CatchReadingLaneScope({
    super.key,
    required ValueNotifier<int>? bodies,
    this.reports = false,
    required super.child,
  }) : super(notifier: bodies);

  final bool reports;

  static bool _isOn(BuildContext context) =>
      (context
              .dependOnInheritedWidgetOfExactType<CatchReadingLaneScope>()
              ?.notifier
              ?.value ??
          0) >
      0;

  @override
  bool updateShouldNotify(CatchReadingLaneScope oldWidget) =>
      super.updateShouldNotify(oldWidget) || reports != oldWidget.reports;
}

/// Caps its [child] at the reading lane and centers it in a wider window.
class CatchReadingLaneLayout extends StatefulWidget {
  /// A page's own body, which is in the lane.
  const CatchReadingLaneLayout({super.key, required this.child}) : _body = true;

  /// What the frame draws with the page: in the lane while the page is.
  const CatchReadingLaneLayout.beside({super.key, required this.child})
    : _body = false;

  final Widget child;
  final bool _body;

  @override
  State<CatchReadingLaneLayout> createState() => _CatchReadingLaneLayoutState();
}

class _CatchReadingLaneLayoutState extends State<CatchReadingLaneLayout> {
  ValueNotifier<int>? _bodies;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget._body) return;
    final scope = context
        .dependOnInheritedWidgetOfExactType<CatchReadingLaneScope>();
    final bodies = scope != null && scope.reports ? scope.notifier : null;
    if (identical(bodies, _bodies)) return;
    _count(_bodies, -1);
    _count(_bodies = bodies, 1);
  }

  @override
  void dispose() {
    _count(_bodies, -1);
    super.dispose();
  }

  /// The card and the dock are built by now, so they hear it after the frame.
  void _count(ValueNotifier<int>? bodies, int change) {
    if (bodies == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => bodies.value += change);
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: widget._body || CatchReadingLaneScope._isOn(context)
            ? GeneratedCatchLayoutTokens.paneLane
            : double.infinity,
      ),
      child: widget.child,
    ),
  );
}
