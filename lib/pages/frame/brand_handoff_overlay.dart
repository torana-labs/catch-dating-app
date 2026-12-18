import 'dart:async';

import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Draws the launch screen's last frame over the app's first, then carries
/// the wordmark into the first screen's [StartupBrandTarget] while the night
/// ink clears, or fades it out when that screen has none.
///
/// It sits above the app's own navigator, so the route underneath can settle
/// (a redirect, a page transition) before the wordmark moves; touches wait
/// until it is gone.
///
/// It can never stay up: a failure while it waits or moves drops it at once,
/// and so does [cap], longer than the slowest handover.
class BrandHandoffOverlay extends StatefulWidget {
  const BrandHandoffOverlay({
    super.key,
    required this.handoff,
    required this.child,
    this.cap = CatchMotion.launchHandoverCap,
  });

  final StartupBrandHandoff handoff;
  final Widget child;

  /// How long the overlay may stay before it steps aside regardless.
  final Duration cap;

  @override
  State<BrandHandoffOverlay> createState() => _BrandHandoffOverlayState();
}

enum _Phase { holding, folding, fading, done }

class _BrandHandoffOverlayState extends State<BrandHandoffOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(vsync: this);
  var _phase = _Phase.holding;
  Duration? _waitStart;
  Rect? _lastTargetRect;
  CatchBrandLanding? _landing;
  Timer? _cap;

  @override
  void initState() {
    super.initState();
    if (widget.handoff.pose == null) {
      _phase = _Phase.done;
      widget.handoff.complete();
      return;
    }
    _cap = Timer(widget.cap, _stepAside);
    SchedulerBinding.instance.addPostFrameCallback(_poll);
  }

  @override
  void dispose() {
    _cap?.cancel();
    _motion.dispose();
    super.dispose();
  }

  /// Removes the overlay now and shows the target's own wordmark.
  void _stepAside() {
    _cap?.cancel();
    widget.handoff.complete();
    if (!mounted || _phase == _Phase.done) return;
    _motion.stop();
    setState(() => _phase = _Phase.done);
  }

  void _poll(Duration now) {
    try {
      _pollOnce(now);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'brand handover',
          context: ErrorDescription('while carrying the wordmark in'),
        ),
      );
      _stepAside();
    }
  }

  /// Checks once a frame for a header to land in, and starts once it has
  /// stopped moving, or fades out when none comes.
  void _pollOnce(Duration now) {
    if (!mounted || _phase != _Phase.holding) return;
    final waited = now - (_waitStart ??= now);
    final box = _targetBox();
    if (box == null) {
      if (waited >= CatchMotion.launchHandoverTargetWait) {
        _run(_Phase.fading);
        return;
      }
    } else {
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final settled = rect == _lastTargetRect;
      _lastTargetRect = rect;
      if (settled || waited >= CatchMotion.launchHandoverSettleWait) {
        final reduced = MediaQueryData.fromView(
          View.of(context),
        ).disableAnimations;
        if (reduced) {
          _run(_Phase.fading);
        } else {
          _landing = CatchBrandLanding.forWordmark(
            rect: rect,
            // The dry baseline: the laid-out one may only be read during
            // layout or paint.
            baseline:
                box.getDryBaseline(box.constraints, TextBaseline.alphabetic) ??
                rect.height,
            color: widget.handoff.targetColor ?? CatchTokens.light.ink,
            hostColor: widget.handoff.targetHostColor,
          );
          _run(_Phase.folding);
        }
        return;
      }
    }
    SchedulerBinding.instance
      ..scheduleFrameCallback(_poll)
      ..scheduleFrame();
  }

  RenderBox? _targetBox() {
    final box = widget.handoff.target?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box;
  }

  void _run(_Phase phase) {
    setState(() => _phase = phase);
    _motion.duration = phase == _Phase.folding
        ? CatchMotion.launchHandoverFold
        : CatchMotion.launchHandoverFade;
    unawaited(_motion.forward(from: 0).whenComplete(_stepAside));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_phase != _Phase.done && widget.handoff.pose != null)
            AbsorbPointer(
              child: AnimatedBuilder(
                animation: _motion,
                builder: (context, _) => _phase == _Phase.holding
                    ? CatchBrandReel.handover(
                        from: widget.handoff.pose!,
                        variant: widget.handoff.variant,
                      )
                    : CatchBrandReel.handoverAt(
                        from: widget.handoff.pose!,
                        variant: widget.handoff.variant,
                        landing: _phase == _Phase.folding ? _landing : null,
                        t: _motion.value,
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
