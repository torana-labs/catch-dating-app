import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter/material.dart';

enum CatchSurfaceTone { surface, raised, primarySoft, transparent }

/// Shadow prominence; the same four token presets are shared by all recipes.
enum CatchSurfaceEmphasis { flat, subtle, raised, floating }

/// The pre-redesign surface: tones, emphasis and free geometry for cards,
/// panels and tappable tiles.
///
/// Legacy: the registry records it as the `legacy` member of `catch.surface`,
/// kept for legacy callers until P7 deletes it. New screens use
/// `CatchSurface` with a block.
class CatchLegacySurface extends StatelessWidget {
  const CatchLegacySurface({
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

  const CatchLegacySurface.card({
    super.key,
    required this.child,
    this.padding = CatchInsets.contentRelaxed,
    this.margin,
    this.width,
    this.height,
    this.borderRole,
    this.borderSpec,
    this.boxShadow,
    this.tone = CatchSurfaceTone.surface,
    this.onTap,
    this.onFocusChange,
    this.duration = CatchMotion.fast,
  }) : assert(borderRole == null || borderSpec == null),
       emphasis = CatchSurfaceEmphasis.subtle,
       radius = CatchRadius.md,
       borderRadius = null,
       backgroundColor = null,
       gradient = null,
       clipBehavior = Clip.none;

  const CatchLegacySurface.tinted({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: CatchSpacing.micro14,
      vertical: CatchSpacing.s3,
    ),
    this.margin,
    this.radius = CatchRadius.sm,
    this.borderRadius,
    this.backgroundColor,
    this.duration = CatchMotion.fast,
  }) : tone = CatchSurfaceTone.primarySoft,
       emphasis = CatchSurfaceEmphasis.flat,
       width = null,
       height = null,
       borderRole = null,
       borderSpec = null,
       gradient = null,
       boxShadow = null,
       clipBehavior = Clip.none,
       onTap = null,
       onFocusChange = null;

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
  Widget build(BuildContext context) => CatchPaintSurface(
    tone: tone,
    emphasis: emphasis,
    padding: padding,
    margin: margin,
    width: width,
    height: height,
    radius: radius,
    borderRadius: borderRadius,
    borderRole: borderRole,
    borderSpec: borderSpec,
    backgroundColor: backgroundColor,
    gradient: gradient,
    boxShadow: boxShadow,
    clipBehavior: clipBehavior,
    onTap: onTap,
    onFocusChange: onFocusChange,
    duration: duration,
    child: child,
  );
}
