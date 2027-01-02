import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Seconds counting down to a moment on the guest phone: "Tables in 10".
///
/// It starts when it first builds and counts whole seconds from [seconds] to
/// zero; a new [seconds] starts it again. [label] sits under the figures and
/// is read with them. Under a disabled TickerMode it holds still, as in
/// goldens.
class CatchCountdownIndicator extends StatefulWidget {
  const CatchCountdownIndicator({super.key, required this.seconds, this.label})
    : assert(seconds > 0, 'Count down from at least one second.');

  final int seconds;
  final String? label;

  @override
  State<CatchCountdownIndicator> createState() =>
      _CatchCountdownIndicatorState();
}

class _CatchCountdownIndicatorState extends State<CatchCountdownIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void didUpdateWidget(CatchCountdownIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seconds != widget.seconds) {
      _controller
        ..duration = Duration(seconds: widget.seconds)
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    // Its own layer: it builds at every frame.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final left = 1 - _controller.value;
          final remaining = (widget.seconds * left).ceil();
          return Semantics(
            container: true,
            label: label,
            value: '$remaining',
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: CatchSpacing.s2,
              children: [
                CatchText(
                  '$remaining',
                  variant: CatchTextVariant.displayHero,
                  numeric: true,
                ),
                if (label != null)
                  CatchText(
                    label,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                    align: TextAlign.center,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
