/// The reveal cinematic: a server-clocked marquee drawn over the guest
/// companion during the shared reveal. This file owns the choreography (the
/// Lottie scene, check-in dots, spokes, particles, vignette and flash for each
/// frame); [CatchCelebrationOverlay] draws it.
library;

import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:catch_consumer_app/companion/event_success_motion_contract.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_plan.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_runtime.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/event_success_moment_presentations.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

/// Tests pin the cinematic to the reference time instead of the wall clock.
final bool _animationsEnabled = !Platform.environment.containsKey(
  'FLUTTER_TEST',
);

const Duration eventSuccessCeremonyTickInterval =
    CatchMotion.eventSuccessCeremonyTick;

/// Server-clocked reveal cinematic composed from the same portable assets and
/// deterministic geometry used by the guest-web runtime.
class RevealCinematicOverlay extends StatefulWidget {
  const RevealCinematicOverlay({
    super.key,
    required this.eventId,
    required this.plan,
    required this.presentation,
    required this.referenceNow,
    required this.momentKind,
    required this.accent,
    required this.foreground,
    required this.checkedInCount,
    required this.tickInterval,
  });

  final String eventId;
  final EventSuccessPlan plan;
  final EventSuccessMomentPresentationContract presentation;
  final DateTime referenceNow;
  final EventSuccessAttendeeMomentKind momentKind;

  /// The moment's accent, which tints the portable assets.
  final Color accent;

  /// The ink the marquee reads against.
  final Color foreground;
  final int checkedInCount;

  /// Injectable for deterministic runtime and widget tests. Production uses
  /// 100ms, keeping phase entry and exit inside the 250ms parity gate.
  final Duration tickInterval;

  @override
  State<RevealCinematicOverlay> createState() => _RevealCinematicOverlayState();
}

class _RevealCinematicOverlayState extends State<RevealCinematicOverlay>
    with SingleTickerProviderStateMixin {
  AnimationController? _clock;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(duration: widget.tickInterval, vsync: this);
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant RevealCinematicOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tickInterval != widget.tickInterval) {
      _clock?.duration = widget.tickInterval;
    }
    if (oldWidget.momentKind != widget.momentKind) {
      _syncClock();
    }
  }

  void _syncClock() {
    if (!_animationsEnabled) return;
    if (widget.momentKind == EventSuccessAttendeeMomentKind.liveReveal) {
      if (!(_clock?.isAnimating ?? false)) _clock?.repeat();
    } else {
      _clock?.stop();
    }
  }

  @override
  void dispose() {
    _clock?.dispose();
    super.dispose();
  }

  EventSuccessCeremonyTimeline? get _timeline {
    final startedAt = widget.plan.revealStartedAt;
    if (startedAt == null) return null;
    return resolveEventSuccessCeremonyTimeline(
      presentation: widget.presentation,
      serverAnchorMillis: startedAt.millisecondsSinceEpoch,
      revealCountdownMs: CatchMotion.eventSuccessCountdown(
        widget.plan.structureConfig.revealCountdownSeconds,
      ).inMilliseconds,
    );
  }

  int get _seed => deriveEventSuccessMomentSeed(
    presentation: widget.presentation,
    eventId: widget.eventId,
    activeRevealRoundIndex: widget.plan.activeRevealRoundIndex,
    serverAnchorMillis:
        widget.plan.revealStartedAt?.millisecondsSinceEpoch ?? 0,
  );

  int get _nowMillis => _animationsEnabled
      ? DateTime.now().millisecondsSinceEpoch
      : widget.referenceNow.millisecondsSinceEpoch;

  @override
  Widget build(BuildContext context) {
    if (widget.momentKind != EventSuccessAttendeeMomentKind.liveReveal) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _clock!,
          builder: (context, _) {
            final frame = resolveEventSuccessMarqueeFrame(
              timeline: _timeline,
              presentation: widget.presentation,
              revealStatus: widget.plan.revealStatus,
              seed: _seed,
              atMillis: _nowMillis,
            );
            if (frame.phase == EventSuccessMarqueePhase.idle) {
              return const SizedBox.shrink();
            }
            return EventSuccessMarqueeImage(
              key: ValueKey<String>('eventSuccessMarquee.${frame.phase.name}'),
              frame: frame,
              accent: widget.accent,
              foreground: widget.foreground,
              checkedInCount: widget.checkedInCount,
            );
          },
        ),
      ),
    );
  }
}

/// The reveal's animated marquee: the Lottie scene, check-in dots, spokes,
/// particles and a phase-driven vignette and flash for one
/// [EventSuccessMarqueeFrame].
class EventSuccessMarqueeImage extends StatelessWidget {
  const EventSuccessMarqueeImage({
    super.key,
    required this.frame,
    required this.accent,
    required this.foreground,
    required this.checkedInCount,
  });

  final EventSuccessMarqueeFrame frame;
  final Color accent;
  final Color foreground;
  final int checkedInCount;

  @override
  Widget build(BuildContext context) {
    final climax = frame.phase == EventSuccessMarqueePhase.climax;
    final settle = frame.phase == EventSuccessMarqueePhase.settle;
    final asset = climax || settle
        ? EventSuccessMotionAsset.sunrise
        : EventSuccessMotionAsset.pulse;
    final lottieProgress = switch (frame.phase) {
      EventSuccessMarqueePhase.anticipation => frame.phaseProgress,
      EventSuccessMarqueePhase.climax => frame.phaseProgress * 0.55,
      EventSuccessMarqueePhase.settle => 0.55 + frame.phaseProgress * 0.45,
      EventSuccessMarqueePhase.idle => 0.0,
    };
    final double vignetteStrength = switch (frame.phase) {
      EventSuccessMarqueePhase.anticipation =>
        0.18 + frame.phaseProgress * 0.42,
      EventSuccessMarqueePhase.climax => 0.55 * (1 - frame.phaseProgress * 0.6),
      EventSuccessMarqueePhase.settle => 0.22 * (1 - frame.phaseProgress),
      EventSuccessMarqueePhase.idle => 0,
    };
    return CatchCelebrationOverlay(
      semanticLabel:
          '${context.l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopySharedReveal} '
          '${frame.phase.name}',
      media: ColorFiltered(
        colorFilter: ColorFilter.mode(
          accent.withValues(alpha: CatchOpacity.revealCinematicAssetTint),
          BlendMode.srcIn,
        ),
        child: Lottie.asset(
          asset.path,
          controller: AlwaysStoppedAnimation<double>(lottieProgress),
          fit: BoxFit.cover,
          repeat: false,
        ),
      ),
      vignette: vignetteStrength,
      flash: climax ? math.max(0.0, 1 - frame.phaseProgress * 5) : 0,
      marksBuilder: _marks,
    );
  }

  /// Lays out the check-in ring, the spokes and the particles for [size].
  List<CatchCelebrationMark> _marks(Size size) {
    final settle = frame.phase == EventSuccessMarqueePhase.settle;
    final climax = frame.phase == EventSuccessMarqueePhase.climax;
    final center = Offset(size.width / 2, size.height * 0.42);
    final radius = math.min(size.width, size.height) * 0.62;
    final anticipation = frame.phase == EventSuccessMarqueePhase.anticipation
        ? frame.phaseProgress
        : 1.0;
    final crowdScale = (checkedInCount / 28).clamp(0.6, 1.4);
    final marks = <CatchCelebrationMark>[];

    final dotCount = math.min(checkedInCount, 28);
    final ringRadius = radius * 0.66;
    for (var index = 0; index < dotCount; index += 1) {
      final beat = math.sin(
        (frame.tickProgress + index / dotCount * 0.5) * math.pi * 2,
      );
      final alpha = ((0.18 + 0.16 * anticipation + 0.08 * beat) * crowdScale)
          .clamp(0.0, 1.0);
      final angle = math.pi * 2 / dotCount * index - math.pi / 2;
      marks.add(
        CatchCelebrationMark.dot(
          center:
              center + Offset(math.cos(angle), math.sin(angle)) * ringRadius,
          extent: CatchSpacing.micro6 + beat,
          color: (index % 5 == 0 ? accent : foreground).withValues(
            alpha: alpha,
          ),
        ),
      );
    }

    if (!settle) {
      final spokeFade = climax ? 1 - frame.phaseProgress : 1.0;
      final rotationTurns =
          frame.seedAngleTurns +
          frame.tickProgress * 0.35 +
          math.pow(anticipation, 1.4) * 1.8;
      for (var index = 0; index < 14; index += 1) {
        marks.add(
          CatchCelebrationMark.spoke(
            origin: center,
            angle: math.pi * 2 * (rotationTurns + index / 14),
            length:
                radius *
                (0.74 - 0.05 * math.sin(index * 2 + frame.tickProgress * 6)),
            width: CatchStroke.focusRing,
            color: accent.withValues(
              alpha: (0.32 + anticipation * 0.48) * spokeFade,
            ),
          ),
        );
      }
    }

    final particleAlpha = switch (frame.phase) {
      EventSuccessMarqueePhase.anticipation => 0.55 + frame.phaseProgress * 0.4,
      EventSuccessMarqueePhase.climax =>
        (1 - frame.phaseProgress).clamp(0.0, 1.0) * 0.95 + 0.18,
      EventSuccessMarqueePhase.settle => (1 - frame.phaseProgress) * 0.4,
      EventSuccessMarqueePhase.idle => 0.0,
    };
    final (progressToCenter, burstOffset) = switch (frame.phase) {
      EventSuccessMarqueePhase.anticipation => (frame.phaseProgress, 0.0),
      EventSuccessMarqueePhase.climax => (
        1 - frame.phaseProgress,
        frame.phaseProgress * radius * 1.6,
      ),
      EventSuccessMarqueePhase.settle => (0.0, radius * 1.6),
      EventSuccessMarqueePhase.idle => (0.0, 0.0),
    };
    for (final particle in frame.particles) {
      final tickShift = math.sin(
        (frame.tickProgress + particle.driftTurns) * math.pi * 2,
      );
      final liveDistance =
          radius * particle.distance * (1 - progressToCenter * 0.78);
      final angle = particle.angleTurns * math.pi * 2;
      final burstAngle = particle.burstTurns * math.pi * 2;
      marks.add(
        CatchCelebrationMark.dot(
          center:
              center +
              Offset(
                math.cos(angle) * liveDistance +
                    math.cos(burstAngle) * burstOffset,
                math.sin(angle) * liveDistance +
                    math.sin(burstAngle) * burstOffset +
                    tickShift * CatchSpacing.micro3,
              ),
          extent:
              CatchSpacing.micro3 * particle.sizeScale * (1 + 0.18 * tickShift),
          color: Color.lerp(foreground, accent, particle.driftTurns)!
              .withValues(
                alpha:
                    CatchOpacity.revealCinematicParticle *
                    particleAlpha.clamp(0.0, 1.0),
              ),
        ),
      );
    }
    return marks;
  }
}
