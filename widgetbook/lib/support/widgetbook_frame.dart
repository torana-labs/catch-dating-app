import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The card a specimen sits in on the Widgetbook canvas.
///
/// The bare canvas paints the tile grey (the Material theme's background, the
/// same colour as `tile` by day and by night), so a frame on it is a block
/// nested in a tile: white by day, the nested grey by night. The frame says so
/// through a [CatchRootScope] and leaves the drawing to [CatchSurface]. Under a
/// [CatchRoot] or inside another frame it is a plain tile on that ground.
/// [clip] rounds the specimen to the frame's corners, for specimens that paint
/// their own fill edge to edge.
class WidgetbookFrame extends StatelessWidget {
  const WidgetbookFrame({
    super.key,
    this.padding = CatchSurfacePadding.md,
    this.clip = false,
    required this.child,
  });

  final CatchSurfacePadding padding;
  final bool clip;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ground = CatchRootScope.maybeOf(context)?.ground;
    final nested = switch (ground) {
      null ||
      CatchGround.tile ||
      CatchGround.colour ||
      CatchGround.nightTile ||
      CatchGround.nightNested => true,
      _ => false,
    };
    Widget surface = CatchSurface(padding: padding, child: child);
    if (clip) {
      surface = ClipRRect(
        borderRadius: BorderRadius.circular(
          nested ? CatchRadius.md : CatchRadius.lg,
        ),
        child: surface,
      );
    }
    if (ground != null) return surface;
    final night = Theme.of(context).brightness == Brightness.dark;
    return CatchRootScope(
      data: CatchRootScopeData(
        theme: night ? CatchThemeMode.night : CatchThemeMode.day,
        sizeClass: CatchRootScope.sizeClassOf(context),
        ground: night ? CatchGround.nightTile : CatchGround.tile,
        reducedMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      ),
      child: surface,
    );
  }
}

/// Gives a case the phone's dark mode when the catalog theme is dark.
///
/// The Widgetbook theme and the golden harness switch only [Theme]. A
/// [CatchRoot] follows the phone's setting, as the app does, so without this a
/// screen specimen draws day colours inside the dark catalog.
class WidgetbookThemeBrightness extends StatelessWidget {
  const WidgetbookThemeBrightness({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final media = MediaQuery.maybeOf(context);
    if (media == null || media.platformBrightness == brightness) return child;
    return MediaQuery(
      data: media.copyWith(platformBrightness: brightness),
      child: child,
    );
  }
}

/// A rounded, outlined stage that a specimen fills edge to edge.
///
/// The outline paints after the specimen. A specimen that fills the stage,
/// such as a screen frame with its own background, would otherwise cover the
/// outline's straight sides and leave only its anti-aliased corners showing.
class WidgetbookOutlinedStage extends StatelessWidget {
  const WidgetbookOutlinedStage({
    super.key,
    required this.color,
    required this.child,
  });

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CatchRadius.lg);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: CatchTokens.of(context).line),
        borderRadius: radius,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: radius),
        child: ClipRRect(borderRadius: radius, child: child),
      ),
    );
  }
}
