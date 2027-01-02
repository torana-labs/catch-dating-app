// catch_ui: internal
import 'package:catch_ui/src/components/catch_failure_shown.dart';
import 'package:flutter/widgets.dart';

/// Sends [CatchFailureShown] each time [child] comes on screen with a failed
/// read, and takes it back when it leaves. The kit's own pieces wrap what they
/// draw in it, so a screen has nothing to remember.
class CatchFailureMarker extends StatefulWidget {
  const CatchFailureMarker({
    super.key,
    this.failed = true,
    required this.child,
  });

  /// Whether [child] shows a failed read now.
  final bool failed;
  final Widget child;

  @override
  State<CatchFailureMarker> createState() => _CatchFailureMarkerState();
}

class _CatchFailureMarkerState extends State<CatchFailureMarker> {
  final _onScreen = ValueNotifier<bool>(false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tell();
  }

  @override
  void didUpdateWidget(CatchFailureMarker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tell();
  }

  @override
  void dispose() {
    _onScreen.value = false;
    super.dispose();
  }

  void _tell() {
    // Another tab, or a page under this one, keeps its widgets but not its
    // tickers.
    final shown = widget.failed && TickerMode.valuesOf(context).enabled;
    if (shown == _onScreen.value) return;
    _onScreen.value = shown;
    if (shown) CatchFailureShown(_onScreen).dispatch(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
