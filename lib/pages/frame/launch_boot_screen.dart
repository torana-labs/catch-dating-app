import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_reel_memory.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The cold-start surface shown above auth and routing in both apps.
///
/// Its first Flutter frame draws the launch screen's lockup where the native
/// launch screen centres it on night ink, so removing the native splash
/// changes no pixel: out over more, with host under it in the Host app (the
/// handoff's [StartupBrandHandoff.variant]). On a Consumer device's first
/// launch the stack then runs the reel ([CatchBrandReelTimeline]) and the
/// second line rises to join the first, the wordmark whole; on every later
/// launch, in the Host app, and with reduced motion, it stays as it is.
/// Either way it records how it leaves the wordmark in the
/// [StartupBrandHandoff], whose overlay carries it on into the first screen.
class LaunchBootScreen extends StatefulWidget {
  const LaunchBootScreen({
    super.key,
    required this.onFirstFlutterFrameReady,
    required this.onAnimationComplete,
    required this.handoff,
    this.playIntro = true,
    this.reelMemory = const SharedPreferencesStartupReelMemory(),
  });

  static const reelKey = ValueKey<String>('launch-boot-reel');
  static const tapTargetKey = ValueKey<String>('launch-boot-tap-target');

  final VoidCallback onFirstFlutterFrameReady;
  final VoidCallback onAnimationComplete;
  final StartupBrandHandoff handoff;
  final bool playIntro;
  final StartupReelMemory reelMemory;

  @override
  State<LaunchBootScreen> createState() => _LaunchBootScreenState();
}

enum _BootPhase { splash, preRoll, reel, joining, landed }

class _LaunchBootScreenState extends State<LaunchBootScreen>
    with TickerProviderStateMixin {
  late final AnimationController _preRoll = AnimationController(
    vsync: this,
    duration: CatchMotion.launchReelPreRoll,
  );
  late final AnimationController _reel = AnimationController(
    vsync: this,
    duration: CatchMotion.launchReelSpan(CatchBrandReelTimeline.durationMs),
  );
  late final AnimationController _join = AnimationController(
    vsync: this,
    duration: CatchMotion.launchReelJoin,
  );
  late final Listenable _scene = Listenable.merge([_preRoll, _reel, _join]);

  var _phase = _BootPhase.splash;
  var _firstFrameScheduled = false;
  var _joined = false;
  var _completionSent = false;
  Timer? _settle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_firstFrameScheduled) return;
    _firstFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFirstFlutterFrameReady();
      unawaited(_start());
    });
  }

  @override
  void didUpdateWidget(covariant LaunchBootScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playIntro && !widget.playIntro) _skip();
  }

  bool get _isHost => widget.handoff.variant == CatchBrandReelVariant.host;

  Future<void> _start() async {
    // The reel is the Consumer app's; Host keeps its lockup still.
    if (!widget.playIntro ||
        _isHost ||
        MediaQuery.disableAnimationsOf(context)) {
      _land();
      return;
    }
    final played = await widget.reelMemory.hasPlayed();
    if (!mounted || _phase != _BootPhase.splash) return;
    if (played) {
      _land();
      return;
    }
    unawaited(widget.reelMemory.markPlayed());
    setState(() => _phase = _BootPhase.preRoll);
    if (!await _completes(_preRoll) || _phase != _BootPhase.preRoll) return;
    setState(() => _phase = _BootPhase.reel);
    if (!await _completes(_reel) || _phase != _BootPhase.reel) return;
    _rise();
  }

  /// Runs [controller] to its end; false if it was stopped or this screen
  /// went away first.
  Future<bool> _completes(AnimationController controller) async {
    try {
      await controller.forward().orCancel;
    } on TickerCanceled {
      return false;
    }
    return mounted;
  }

  void _rise() {
    setState(() => _phase = _BootPhase.joining);
    _joined = true;
    unawaited(
      _completes(_join).then((completed) {
        if (completed) _settle = Timer(CatchMotion.launchReelSettle, _land);
      }),
    );
  }

  void _skip() {
    switch (_phase) {
      case _BootPhase.preRoll:
      case _BootPhase.reel:
        _preRoll.stop();
        _reel
          ..stop()
          ..value = 1;
        _rise();
      case _BootPhase.splash:
      case _BootPhase.joining:
      case _BootPhase.landed:
        break;
    }
  }

  void _land() {
    if (!mounted || _completionSent) return;
    setState(() => _phase = _BootPhase.landed);
    _completionSent = true;
    widget.handoff.begin(
      _joined ? CatchBrandReelMode.joined : CatchBrandReelMode.stacked,
    );
    widget.onAnimationComplete();
  }

  double _scaleBlend() => switch (_phase) {
    _BootPhase.splash => 0,
    _BootPhase.preRoll => CatchMotion.easeInOutCurve.transform(_preRoll.value),
    _BootPhase.landed when !_joined => 0,
    _ => 1,
  };

  CatchBrandReelFrame _frame() => switch (_phase) {
    _BootPhase.splash || _BootPhase.preRoll => CatchBrandReelFrame.splash,
    _BootPhase.reel => CatchBrandReelTimeline.frameAt(
      _reel.value * CatchBrandReelTimeline.durationMs,
    ),
    _BootPhase.joining => CatchBrandReelFrame.settled.withJoin(
      CatchMotion.launchReelJoinCurve.transform(_join.value),
    ),
    _BootPhase.landed =>
      _joined
          ? CatchBrandReelFrame.settled.withJoin(1)
          : CatchBrandReelFrame.splash,
  };

  @override
  void dispose() {
    _settle?.cancel();
    _preRoll.dispose();
    _reel.dispose();
    _join.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skippable = _phase == _BootPhase.preRoll || _phase == _BootPhase.reel;
    return Semantics(
      key: LaunchBootScreen.reelKey,
      container: true,
      label: _isHost
          ? context.l10n.appTitleHost
          : context.l10n.appTitleConsumer,
      child: AnimatedBuilder(
        animation: _scene,
        builder: (context, _) => CatchBrandReel(
          key: LaunchBootScreen.tapTargetKey,
          frame: _frame(),
          scaleBlend: _scaleBlend(),
          variant: widget.handoff.variant,
          onTap: skippable ? _skip : null,
        ),
      ),
    );
  }
}
