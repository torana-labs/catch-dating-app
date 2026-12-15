part of '../event_success_companion_screen.dart';

class CompanionStageMotifImage extends StatefulWidget {
  const CompanionStageMotifImage._({
    required this.accent,
    required this.foreground,
    required this.visualAsset,
    required this.idlePulsePeriodMs,
  });

  final Color accent;
  final Color foreground;
  final EventSuccessMotionAsset visualAsset;
  final int idlePulsePeriodMs;

  @override
  State<CompanionStageMotifImage> createState() =>
      _CompanionStageMotifImageState();
}

class CompanionStageTransitionViewport extends StatelessWidget {
  const CompanionStageTransitionViewport({
    super.key,
    required this.momentKey,
    required this.child,
  });

  final String momentKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: CatchMotion.slow,
      switchInCurve: CatchMotion.standardCurve,
      switchOutCurve: CatchMotion.easeInCubicCurve,
      transitionBuilder: (child, animation) {
        final fade = CurvedAnimation(
          parent: animation,
          curve: CatchMotion.standardCurve,
        );
        final offset = Tween<Offset>(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(fade);
        final scale = Tween<double>(begin: 0.96, end: 1).animate(fade);
        return FadeTransition(
          opacity: fade,
          child: SlideTransition(
            position: offset,
            child: ScaleTransition(scale: scale, child: child),
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey(momentKey), child: child),
    );
  }
}

/// A pressable stage block: the system surface with its own press
/// feedback, for a target that is not a chip or a button.
class CompanionBouncySurface extends StatelessWidget {
  const CompanionBouncySurface({
    super.key,
    required this.child,
    required this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => CatchSurface(
    block: CatchSurfaceBlock.plain,
    padding: CatchSurfacePadding.none,
    onPress: onTap,
    semanticLabel: semanticLabel,
    child: child,
  );
}

/// One answer on the stage: a single-choice chip.
class CompanionBouncyChip extends StatelessWidget {
  const CompanionBouncyChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CatchChip.choice(
    label: label,
    selected: active,
    mode: CatchChipMode.single,
    onPressed: onTap,
  );
}
