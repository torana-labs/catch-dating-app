import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:material_ui/material_ui.dart';

/// dot: a status or a format. ring: a step not reached. `@catch/web-ui` names
/// them as `kind`, with a check and a number that only web pages draw.
enum CatchMarkerVariant { dot, ring }

/// Its diameter: 8, 10 or 12.
enum CatchMarkerSize {
  sm(CatchSpacing.s2),
  md(CatchSpacing.micro10),
  lg(CatchSpacing.s3);

  const CatchMarkerSize(this.extent);

  final double extent;
}

/// The marker's colour. [format] takes the marker's own format, then the
/// nearest root's, then run.
enum CatchMarkerTone { ink, muted, success, warning, danger, format }

/// Dots and rings: status lights, plan steps, legend keys.
///
/// The system Marker. It is decorative: the row or legend beside it carries
/// the meaning, so it excludes itself from semantics. A [live] marker pulses
/// for the step happening now; it holds still when the platform or the root
/// asks for reduced motion.
class CatchMarker extends StatefulWidget with CatchRowLead {
  const CatchMarker({
    super.key,
    this.variant = CatchMarkerVariant.dot,
    this.size = CatchMarkerSize.md,
    this.tone = CatchMarkerTone.ink,
    this.format,
    this.live = false,
  });

  final CatchMarkerVariant variant;
  final CatchMarkerSize size;
  final CatchMarkerTone tone;
  final CatchFormat? format;
  final bool live;

  /// How far the live pulse spreads beyond the dot.
  static const double _pulseSpread = CatchComponentLayout.markerPulseSpread;

  /// The colour [tone] paints on [ground], for legends that draw a key
  /// without a marker.
  static Color colorOf(
    BuildContext context, {
    required CatchMarkerTone tone,
    CatchFormat? format,
  }) {
    final t = CatchTokens.of(context);
    return switch (tone) {
      CatchMarkerTone.ink => t.ink,
      CatchMarkerTone.muted => t.ink3,
      CatchMarkerTone.success => t.formatCourts,
      CatchMarkerTone.warning => t.formatGames,
      CatchMarkerTone.danger => t.formatRun,
      CatchMarkerTone.format =>
        (format ?? CatchRootScope.maybeOf(context)?.format ?? CatchFormat.run)
            .accent,
    };
  }

  @override
  State<CatchMarker> createState() => _CatchMarkerState();
}

class _CatchMarkerState extends State<CatchMarker>
    with SingleTickerProviderStateMixin {
  AnimationController? _pulse;

  bool _reducedMotion(BuildContext context) =>
      (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
      (CatchRootScope.maybeOf(context)?.reducedMotion ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(CatchMarker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final wanted = widget.live && !_reducedMotion(context);
    if (wanted && _pulse == null) {
      _pulse = AnimationController(
        vsync: this,
        duration: GeneratedCatchDurationTokens.pulse,
      )..repeat();
    } else if (!wanted && _pulse != null) {
      _pulse!.dispose();
      _pulse = null;
    }
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = CatchMarker.colorOf(
      context,
      tone: widget.tone,
      format: widget.format,
    );
    Widget marker = SizedBox.square(
      dimension: widget.size.extent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.variant == CatchMarkerVariant.ring ? null : color,
          border: widget.variant == CatchMarkerVariant.ring
              ? Border.all(color: color, width: CatchStroke.focusRing)
              : null,
        ),
      ),
    );
    final pulse = _pulse;
    if (pulse != null) {
      // Its own layer, so what it sits beside is not painted at each step.
      marker = RepaintBoundary(
        child: AnimatedBuilder(
          animation: pulse,
          child: marker,
          builder: (context, child) {
            // Grows from the dot and fades out by 70% of the cycle.
            final progress = (pulse.value / 0.7).clamp(0.0, 1.0);
            return DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: CatchElevation.ring(
                  color.withValues(alpha: 1 - progress),
                  CatchMarker._pulseSpread * progress,
                ),
              ),
              child: child,
            );
          },
        ),
      );
    }
    return ExcludeSemantics(child: marker);
  }
}
