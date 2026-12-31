import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_adaptive_platform.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:flutter/rendering.dart' show RenderAspectRatio;
import 'package:material_ui/material_ui.dart';

/// plain: no box. tile: the grey block. spotlight: one per screen, in an event
/// colour or ink. floating: white with a shadow. band: an edge-to-edge web
/// section. `@catch/web-ui` names the same five.
enum CatchSurfaceBlock { plain, tile, spotlight, floating, band }

/// A spotlight's colour (a format or [ink]) or a band's (a format, [ink] or
/// [tile]). `@catch/web-ui` names the same seven.
enum CatchSurfaceColor {
  run,
  dinner,
  games,
  courts,
  nightsOut,
  ink,
  tile;

  /// The format this colour is, or null for [ink] and [tile].
  CatchFormat? get format => switch (this) {
    run => CatchFormat.run,
    dinner => CatchFormat.dinner,
    games => CatchFormat.games,
    courts => CatchFormat.courts,
    nightsOut => CatchFormat.nightsOut,
    ink || tile => null,
  };
}

/// Inner padding: none, 12, 16 or 20.
enum CatchSurfacePadding {
  none(CatchSpacing.s0),
  sm(CatchSpacing.s3),
  md(CatchSpacing.s4),
  lg(CatchSpacing.s5);

  const CatchSurfacePadding(this.extent);

  final double extent;
}

/// The blocks every screen is built from, and the only component that draws a
/// filled box.
///
/// A surface tells everything inside it what it sits on, through a
/// [CatchRootScope] with its children's ground: a tile inside a tile
/// becomes the nested block, inside a coloured spotlight it goes translucent
/// white, and an ink spotlight turns night. A tile in any box has 16 corners, a
/// tile straight on a floating block 20, by day and at night. [padding] null takes
/// the block's default: none for plain, 20 for spotlight, floating and a
/// band's top and bottom, 12 for a nested tile, otherwise 16. [onPress] makes
/// the whole block a button with the shared press feedback; [aspect] holds a
/// width-over-height shape with the content at the bottom.
class CatchSurface extends StatelessWidget {
  const CatchSurface({
    super.key,
    this.block = CatchSurfaceBlock.tile,
    this.color,
    this.padding,
    this.onPress,
    this.aspect,
    this.semanticLabel,
    this.corners,
    required this.child,
  }) : assert(aspect == null || aspect > 0);

  final CatchSurfaceBlock block;

  /// Spotlight and band only; other blocks ignore it.
  final CatchSurfaceColor? color;
  final CatchSurfacePadding? padding;
  final VoidCallback? onPress;

  /// Width over height.
  final double? aspect;

  /// The button's label when [onPress] is set.
  final String? semanticLabel;

  /// The corners of one piece of a list, which a section sets where each row
  /// is its own box. Null takes the block's.
  final BorderRadius? corners;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    final ground = CatchRootScope.groundOf(context);
    final look = _SurfaceLook.resolve(
      block: block,
      color: color,
      ground: ground,
      inside: _insideBox(context),
      tokens: tokens,
      brightness: Theme.of(context).brightness,
    );
    // Android's boxes are a step tighter than Apple's.
    final radius =
        corners ??
        (block == CatchSurfaceBlock.tile
            ? tileCornersOf(context)
            : look.radius);

    final vertical = (padding ?? look.padding).extent;
    final horizontal = block == CatchSurfaceBlock.band
        ? _gutter(CatchRootScope.sizeClassOf(context))
        : vertical;
    Widget content = Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical),
      child: aspect == null
          ? child
          : Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [child],
            ),
    );

    final press = onPress;
    if (press != null) {
      content = Semantics(
        button: true,
        label: semanticLabel,
        child: ClipRRect(
          borderRadius: radius,
          child: CatchRowPressSurface(
            onTap: press,
            semantics: CatchRowPressSurfaceMode.focus,
            expandToMaxWidth: false,
            child: content,
          ),
        ),
      );
    }

    // The children's ground: a scope with the new ground (and format or
    // theme), the ground's ink for text and icons, and the theme it implies.
    final parent = CatchRootScope.maybeOf(context);
    final parentTheme = catchThemeOf(context);
    final childTheme = look.childTheme ?? parentTheme;
    final childFormat = look.childFormat ?? parent?.format;
    final inked = content;
    content = CatchRootScope(
      data: CatchRootScopeData(
        theme: childTheme,
        sizeClass: parent?.sizeClass ?? CatchWindowSize.compact,
        format: childFormat,
        register: CatchRootScope.registerOf(context),
        ground: look.childGround,
        reducedMotion:
            parent?.reducedMotion ??
            MediaQuery.maybeDisableAnimationsOf(context) ??
            false,
      ),
      child: Builder(
        builder: (context) {
          final ink = catchGroundInk(
            CatchTokens.of(context),
            look.childGround,
            childFormat,
          );
          return DefaultTextStyle.merge(
            style: TextStyle(color: ink),
            child: IconTheme.merge(
              data: IconThemeData(color: ink),
              child: inked,
            ),
          );
        },
      ),
    );
    if (childTheme != parentTheme) {
      content = Theme(data: catchThemeData(childTheme), child: content);
    }

    if (block != CatchSurfaceBlock.plain) {
      content = CatchBoxScope(
        inBox:
            block == CatchSurfaceBlock.tile ||
            block == CatchSurfaceBlock.spotlight,
        child: content,
      );
    }

    final ratio = aspect;
    if (ratio != null) {
      content = _AspectAtLeast(aspectRatio: ratio, child: content);
    }
    if (look.fill == null) return content;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: look.fill,
        borderRadius: radius,
        boxShadow: look.shadow,
      ),
      child: content,
    );
  }

  /// A tile's corners where [context] is: 20, a step tighter inside another
  /// box and in Android's lists.
  static BorderRadius tileCornersOf(BuildContext context) =>
      BorderRadius.circular(
        usesAndroidLists(context) || _insideBox(context)
            ? CatchRadius.md
            : CatchRadius.lg,
      );

  /// Whether a tile here is a small box in a box. The ground alone cannot say:
  /// an ink block has the ground of a night page, and a night sheet that of a
  /// night tile. It does say so for a coloured band or sheet, which is no box
  /// but still frames its tiles.
  static bool _insideBox(BuildContext context) =>
      CatchBoxScope.of(context) ||
      switch (CatchRootScope.groundOf(context)) {
        CatchGround.tile || CatchGround.colour => true,
        _ => false,
      };

  static double _gutter(CatchWindowSize sizeClass) => switch (sizeClass) {
    CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
    CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
    CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
  };
}

/// One block's paint and the ground it gives its children, transcribed from
/// the system's `Surface.tsx` and `catch.css`.
@immutable
class _SurfaceLook {
  const _SurfaceLook({
    required this.fill,
    required this.radius,
    required this.childGround,
    required this.padding,
    this.shadow,
    this.childFormat,
    this.childTheme,
  });

  factory _SurfaceLook.resolve({
    required CatchSurfaceBlock block,
    required CatchSurfaceColor? color,
    required CatchGround ground,
    required bool inside,
    required CatchTokens tokens,
    required Brightness brightness,
  }) {
    final xl = BorderRadius.circular(CatchRadius.xl);
    switch (block) {
      case CatchSurfaceBlock.plain:
        return _SurfaceLook(
          fill: null,
          radius: BorderRadius.zero,
          childGround: ground,
          padding: CatchSurfacePadding.none,
        );
      case CatchSurfaceBlock.tile:
        final radius = BorderRadius.circular(
          inside ? CatchRadius.md : CatchRadius.lg,
        );
        final padding = inside
            ? CatchSurfacePadding.sm
            : CatchSurfacePadding.md;
        final onTile =
            ground == CatchGround.tile ||
            ground == CatchGround.colour ||
            ground == CatchGround.nightTile;
        if (onTile) {
          return _SurfaceLook(
            fill: ground == CatchGround.colour
                ? CatchTokens.editorialWhite.withValues(
                    alpha: GeneratedCatchOpacityTokens.onColour,
                  )
                : tokens.nested,
            radius: radius,
            childGround: ground.isNight
                ? CatchGround.night
                : CatchGround.nested,
            padding: padding,
          );
        }
        return _SurfaceLook(
          fill: tokens.tile,
          radius: radius,
          childGround: ground.isNight
              ? CatchGround.nightTile
              : CatchGround.tile,
          padding: padding,
        );
      case CatchSurfaceBlock.spotlight:
        final format = color?.format;
        if (format != null) {
          return _SurfaceLook(
            fill: format.accent,
            radius: xl,
            childGround: CatchGround.colour,
            childFormat: format,
            childTheme: CatchThemeMode.day,
            padding: CatchSurfacePadding.lg,
          );
        }
        return _SurfaceLook(
          fill: ground.isNight ? tokens.tile : CatchTokens.light.ink,
          radius: xl,
          childGround: CatchGround.night,
          childTheme: CatchThemeMode.night,
          padding: CatchSurfacePadding.lg,
        );
      case CatchSurfaceBlock.floating:
        return _SurfaceLook(
          fill: ground.isNight ? tokens.tile : tokens.ground,
          radius: xl,
          shadow: CatchElevation.float(brightness),
          childGround: ground.isNight
              ? CatchGround.nightTile
              : CatchGround.ground,
          padding: CatchSurfacePadding.lg,
        );
      case CatchSurfaceBlock.band:
        final format = color?.format;
        return switch (color) {
          null => _SurfaceLook(
            fill: tokens.ground,
            radius: BorderRadius.zero,
            childGround: ground,
            padding: CatchSurfacePadding.lg,
          ),
          CatchSurfaceColor.ink => _SurfaceLook(
            fill: CatchTokens.dark.ground,
            radius: BorderRadius.zero,
            childGround: CatchGround.night,
            childTheme: CatchThemeMode.night,
            padding: CatchSurfacePadding.lg,
          ),
          CatchSurfaceColor.tile => _SurfaceLook(
            fill: tokens.tile,
            radius: BorderRadius.zero,
            childGround: CatchGround.tile,
            padding: CatchSurfacePadding.lg,
          ),
          _ => _SurfaceLook(
            fill: format!.accent,
            radius: BorderRadius.zero,
            childGround: CatchGround.colour,
            childFormat: format,
            childTheme: CatchThemeMode.day,
            padding: CatchSurfacePadding.lg,
          ),
        };
    }
  }

  final Color? fill;
  final BorderRadius radius;
  final List<BoxShadow>? shadow;
  final CatchGround childGround;
  final CatchFormat? childFormat;
  final CatchThemeMode? childTheme;
  final CatchSurfacePadding padding;
}

/// Holds [aspectRatio] while its content fits, and grows taller than it when
/// large text needs the room.
class _AspectAtLeast extends AspectRatio {
  const _AspectAtLeast({required super.aspectRatio, super.child});

  @override
  RenderAspectRatio createRenderObject(BuildContext context) =>
      _RenderAspectAtLeast(aspectRatio: aspectRatio);
}

class _RenderAspectAtLeast extends RenderAspectRatio {
  _RenderAspectAtLeast({required super.aspectRatio});

  Size _grown(Size shape, double contentHeight) =>
      Size(shape.width, math.max(shape.height, contentHeight));

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    super.computeMinIntrinsicHeight(width),
    child?.getMinIntrinsicHeight(width) ?? 0,
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    super.computeMaxIntrinsicHeight(width),
    child?.getMaxIntrinsicHeight(width) ?? 0,
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final shape = super.computeDryLayout(constraints);
    final child = this.child;
    if (constraints.hasBoundedHeight || child == null) return shape;
    return _grown(shape, child.getMinIntrinsicHeight(shape.width));
  }

  @override
  void performLayout() {
    final shape = super.computeDryLayout(constraints);
    final child = this.child;
    if (constraints.hasBoundedHeight || child == null) {
      size = shape;
      child?.layout(BoxConstraints.tight(size));
      return;
    }
    child.layout(
      BoxConstraints.tightFor(
        width: shape.width,
      ).copyWith(minHeight: shape.height),
      parentUsesSize: true,
    );
    size = child.size;
  }
}
