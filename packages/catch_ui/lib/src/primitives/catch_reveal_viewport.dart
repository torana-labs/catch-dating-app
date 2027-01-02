import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Content that fades and grows into its place on the clock its caller runs,
/// such as the parts of the sign-in page. Pages open as the phone's own do.
class CatchRevealViewport extends StatefulWidget {
  const CatchRevealViewport({
    super.key,
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  State<CatchRevealViewport> createState() => _CatchRevealViewportState();
}

class _CatchRevealViewportState extends State<CatchRevealViewport> {
  late CurvedAnimation _curved;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _configureAnimation();
  }

  @override
  void didUpdateWidget(CatchRevealViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.animation, widget.animation)) {
      _curved.dispose();
      _configureAnimation();
    }
  }

  void _configureAnimation() {
    _curved = CurvedAnimation(
      parent: widget.animation,
      curve: CatchMotion.standardCurve,
      reverseCurve: CatchMotion.easeInCubicCurve,
    );
    _scale = Tween<double>(begin: 0.985, end: 1).animate(_curved);
  }

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _curved,
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}
