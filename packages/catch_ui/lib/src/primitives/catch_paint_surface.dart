// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_surface_tone.dart';
import 'package:material_ui/material_ui.dart';

export 'package:catch_ui/src/primitives/catch_surface_tone.dart';

/// The filled box the catch_ui components draw themselves with: a tone or
/// colour, a shadow preset, a radius, an optional semantic border and an
/// optional tap. Internal to catch_ui and never exported; screens compose
/// with `CatchSurface`, the one public component that draws a filled box.
class CatchPaintSurface extends StatelessWidget {
  const CatchPaintSurface({
    super.key,
    required this.child,
    this.tone = CatchSurfaceTone.surface,
    this.emphasis = CatchSurfaceEmphasis.flat,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.radius = CatchRadius.lg,
    this.borderRadius,
    this.borderRole,
    this.borderSpec,
    this.backgroundColor,
    this.gradient,
    this.boxShadow,
    this.clipBehavior = Clip.none,
    this.onTap,
    this.onFocusChange,
    this.duration = CatchMotion.fast,
  }) : assert(borderRole == null || borderSpec == null);

  final Widget child;
  final CatchSurfaceTone tone;
  final CatchSurfaceEmphasis emphasis;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final double radius;
  final BorderRadius? borderRadius;

  /// Semantic border role for standard surface containment.
  final CatchBorderRole? borderRole;

  /// Resolved semantic border for stateful or custom-pigment containment.
  final CatchBorderSpec? borderSpec;

  final Color? backgroundColor;
  final Gradient? gradient;
  final List<BoxShadow>? boxShadow;
  final Clip clipBehavior;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onFocusChange;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final effectiveDuration =
        MediaQuery.maybeOf(context)?.disableAnimations == true
        ? Duration.zero
        : duration;
    final effectiveBorderRadius = borderRadius ?? BorderRadius.circular(radius);
    final border =
        borderSpec ??
        (borderRole == null ? null : CatchBorder.resolve(t, borderRole!));
    final content = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    final borderDecoration = border == null || border.width <= 0
        ? null
        : BoxDecoration(
            borderRadius: effectiveBorderRadius,
            border: Border.all(color: border.color, width: border.width),
          );
    final decorated = AnimatedContainer(
      duration: effectiveDuration,
      curve: CatchMotion.standardCurve,
      width: width,
      height: height,
      margin: margin,
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: gradient == null ? backgroundColor ?? _color(t) : null,
        gradient: gradient,
        borderRadius: effectiveBorderRadius,
        boxShadow: boxShadow ?? _shadows,
      ),
      foregroundDecoration: borderDecoration,
      child: onTap == null
          ? content
          : CatchPressSurface(
              onTap: onTap,
              onFocusChange: onFocusChange,
              shape: RoundedRectangleBorder(
                borderRadius: effectiveBorderRadius,
              ),
              child: content,
            ),
    );

    if (onTap == null) return decorated;
    return Semantics(button: true, child: decorated);
  }

  Color _color(CatchTokens t) {
    return switch (tone) {
      CatchSurfaceTone.surface => t.surface,
      CatchSurfaceTone.raised => t.raised,
      CatchSurfaceTone.primarySoft => t.primarySoft,
      CatchSurfaceTone.transparent => Colors.transparent,
    };
  }

  List<BoxShadow> get _shadows {
    return switch (emphasis) {
      CatchSurfaceEmphasis.flat => CatchElevation.none,
      CatchSurfaceEmphasis.subtle => CatchElevation.card,
      CatchSurfaceEmphasis.raised => CatchElevation.raised,
      CatchSurfaceEmphasis.floating => CatchElevation.overlay,
    };
  }
}
