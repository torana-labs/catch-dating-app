// catch_ui: export show CatchRoot, CatchRootScope, CatchRootScopeData
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_theme.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// What a [CatchRootScope] publishes: the theme, size class, format,
/// register, ground and motion preference a component reads to draw itself.
///
/// The system's `useCatch()` value. [theme] is always the resolved value,
/// never "follow the phone".
@immutable
class CatchRootScopeData {
  const CatchRootScopeData({
    required this.theme,
    required this.sizeClass,
    this.paneClass,
    this.margin,
    this.format,
    this.register = CatchRegister.app,
    required this.ground,
    this.reducedMotion = false,
  });

  final CatchThemeMode theme;
  final CatchWindowSize sizeClass;

  /// How wide the pane is that this stands in, or null where it has the window
  /// to itself. It decides what spreads out: a page's sides, the gap between
  /// its sections, a section's columns. Text sizes, and whether a choice opens
  /// in a sheet, follow [sizeClass].
  final CatchWindowSize? paneClass;

  /// The side margin of a page in a window wider than a page runs, or null
  /// where its [paneClass] gives it.
  final double? margin;

  /// The event this content is about: accent parts pick up its colour.
  final CatchFormat? format;
  final CatchRegister register;

  /// What the component sits on.
  final CatchGround ground;
  final bool reducedMotion;

  /// These values with [register] in place of this register: what a brand
  /// island inside a quiet Host screen publishes, as
  /// `CatchRootScope(data: CatchRootScope.of(context).copyWith(register:
  /// CatchRegister.app), child: ...)`. With [paneClass], what a pane
  /// publishes, and with [margin], what a screen does.
  CatchRootScopeData copyWith({
    CatchRegister? register,
    CatchWindowSize? paneClass,
    double? margin,
  }) => CatchRootScopeData(
    theme: theme,
    sizeClass: sizeClass,
    paneClass: paneClass ?? this.paneClass,
    margin: margin ?? this.margin,
    format: format,
    register: register ?? this.register,
    ground: ground,
    reducedMotion: reducedMotion,
  );

  /// What one of several panes side by side tells what stands in it: it is
  /// this [wide], and the page's [margin] ends at it.
  CatchRootScopeData beside(double wide) => CatchRootScopeData(
    theme: theme,
    sizeClass: sizeClass,
    paneClass: CatchWindowSize.fromWidth(wide),
    format: format,
    register: register,
    ground: ground,
    reducedMotion: reducedMotion,
  );

  @override
  bool operator ==(Object other) =>
      other is CatchRootScopeData &&
      other.theme == theme &&
      other.sizeClass == sizeClass &&
      other.paneClass == paneClass &&
      other.margin == margin &&
      other.format == format &&
      other.register == register &&
      other.ground == ground &&
      other.reducedMotion == reducedMotion;

  @override
  int get hashCode => Object.hash(
    theme,
    sizeClass,
    paneClass,
    margin,
    format,
    register,
    ground,
    reducedMotion,
  );
}

/// Publishes where a component sits, as [CatchRootScopeData]. [CatchRoot]
/// puts the first one at the top of a screen and `CatchSurface` publishes one
/// with its children's ground; read it with [CatchRootScope.of].
class CatchRootScope extends InheritedWidget {
  const CatchRootScope({super.key, required this.data, required super.child});

  final CatchRootScopeData data;

  /// The nearest scope's values. Asserts that a [CatchRoot] is above
  /// [context].
  static CatchRootScopeData of(BuildContext context) {
    final data = maybeOf(context);
    assert(data != null, 'No CatchRoot above this widget.');
    return data!;
  }

  /// The nearest scope's values, or null outside every [CatchRoot].
  static CatchRootScopeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchRootScope>()?.data;

  /// The size class components lay out for: compact outside a root.
  static CatchWindowSize sizeClassOf(BuildContext context) =>
      maybeOf(context)?.sizeClass ?? CatchWindowSize.compact;

  /// The size class a page lays its sections out for: its pane's, or the
  /// window's where it has that to itself.
  static CatchWindowSize paneClassOf(BuildContext context) =>
      maybeOf(context)?.paneClass ?? sizeClassOf(context);

  /// The side margin of a page and of its top bar and dock, from the width of
  /// its pane or window: 20 on a phone, 32 on a medium one and 48 on an
  /// expanded one. In a wider window they grow, so the three stay one column.
  static double gutterOf(BuildContext context) =>
      maybeOf(context)?.margin ?? gutterFor(paneClassOf(context));

  /// The sides that keep a page to its full width, as its web page does, in a
  /// frame this [wide]. Null where the page fills it.
  static double? marginFor(double wide) {
    final margin = (wide - GeneratedCatchWebsiteTokens.profileContentMax) / 2;
    return margin > GeneratedCatchLayoutTokens.gutterExpanded ? margin : null;
  }

  static double gutterFor(CatchWindowSize size) => switch (size) {
    CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
    CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
    CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
  };

  /// The register text speaks in: the nearest scope's, or the app's default
  /// ([CatchRoot.defaultRegister]) outside every root, as in a dialog.
  static CatchRegister registerOf(BuildContext context) =>
      maybeOf(context)?.register ?? CatchRoot.defaultRegister;

  /// Everything [context] is told, with another [ground]: what a box that
  /// paints its own fill publishes for what stands on it.
  static CatchRootScopeData dataOn(BuildContext context, CatchGround ground) {
    final here = maybeOf(context);
    return CatchRootScopeData(
      theme: catchThemeOf(context),
      sizeClass: sizeClassOf(context),
      paneClass: here?.paneClass,
      margin: here?.margin,
      format: here?.format,
      register: registerOf(context),
      ground: ground,
      reducedMotion:
          here?.reducedMotion ??
          MediaQuery.maybeDisableAnimationsOf(context) ??
          false,
    );
  }

  /// The ground components paint for. Outside a root it follows the ambient
  /// theme: the night ground under a dark theme, the white ground otherwise.
  static CatchGround groundOf(BuildContext context) =>
      maybeOf(context)?.ground ??
      (Theme.of(context).brightness == Brightness.dark
          ? CatchGround.night
          : CatchGround.ground);

  @override
  bool updateShouldNotify(CatchRootScope oldWidget) => data != oldWidget.data;
}

/// Sets the theme, size class, format and register for everything inside it,
/// and paints the ground. Wrap each screen (or the whole app) once.
///
/// [register] null takes the register of the root or brand island around
/// this one, else the app's [defaultRegister]: the guest app speaks in
/// [CatchRegister.app], and the Host app sets [CatchRegister.quiet] once at
/// its root, so its screens never pass it.
///
/// [theme] null follows the phone's dark-mode setting; pass
/// [CatchThemeMode.night] only to force night (the door, the live console,
/// staff screens) and [CatchThemeMode.day] only to force white. [size] null
/// measures the root's own width. The root installs `CatchTheme.light` or
/// `.dark`, so [CatchTokens.of] and `Theme.of` resolve inside it, publishes a
/// [CatchRootScope], and paints the ground with body text and 20px icons in
/// the ground's ink. It never scrolls, pads or constrains, and it is not a
/// [Scaffold].
class CatchRoot extends StatelessWidget {
  const CatchRoot({
    super.key,
    this.theme,
    this.size,
    this.format,
    this.register,
    required this.child,
  });

  /// The register every root speaks in when neither it nor a root around it
  /// sets one. An app sets it once, before its first frame; the Host app sets
  /// [CatchRegister.quiet].
  static CatchRegister defaultRegister = CatchRegister.app;

  final CatchThemeMode? theme;
  final CatchWindowSize? size;
  final CatchFormat? format;
  final CatchRegister? register;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final resolved =
        theme ??
        (MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark
            ? CatchThemeMode.night
            : CatchThemeMode.day);
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final register = this.register ?? CatchRootScope.registerOf(context);
    final ground = resolved == CatchThemeMode.night
        ? CatchGround.night
        : CatchGround.ground;
    final painted = Builder(
      builder: (context) {
        final tokens = CatchTokens.of(context);
        final ink = catchGroundInk(tokens, ground, format);
        return ColoredBox(
          color: tokens.ground,
          child: DefaultTextStyle(
            // The body role has one size at every size class.
            style: CatchTextVariant.body
                .style(CatchWindowSize.compact)
                .copyWith(color: ink),
            child: IconTheme(
              data: IconThemeData(color: ink, size: CatchIconSize.control),
              child: child,
            ),
          ),
        );
      },
    );
    CatchRootScopeData data(CatchWindowSize sizeClass) => CatchRootScopeData(
      theme: resolved,
      sizeClass: sizeClass,
      format: format,
      register: register,
      ground: ground,
      reducedMotion: reducedMotion,
    );
    final fixed = size;
    return Theme(
      data: catchThemeData(resolved),
      child: fixed != null
          ? CatchRootScope(data: data(fixed), child: painted)
          : LayoutBuilder(
              builder: (context, constraints) => CatchRootScope(
                data: data(CatchWindowSize.fromWidth(constraints.maxWidth)),
                child: painted,
              ),
            ),
    );
  }
}

/// The Catch theme for a resolved [CatchThemeMode].
ThemeData catchThemeData(CatchThemeMode theme) =>
    theme == CatchThemeMode.night ? CatchTheme.dark : CatchTheme.light;

/// The theme a context resolves to: its root scope's, or the ambient theme's
/// brightness outside a root.
CatchThemeMode catchThemeOf(BuildContext context) =>
    CatchRootScope.maybeOf(context)?.theme ??
    (Theme.of(context).brightness == Brightness.dark
        ? CatchThemeMode.night
        : CatchThemeMode.day);

/// Text and icon colour on [ground]: the theme's ink on the day grounds, the
/// night ink on the night grounds, and the format's ink on a colour.
Color catchGroundInk(
  CatchTokens tokens,
  CatchGround ground,
  CatchFormat? format,
) => switch (ground) {
  CatchGround.ground || CatchGround.tile || CatchGround.nested => tokens.ink,
  CatchGround.night ||
  CatchGround.nightTile ||
  CatchGround.nightNested => CatchTokens.dark.ink,
  CatchGround.colour => format?.ink ?? tokens.onFormat,
};

/// The quiet fill that shows on [ground], for a badge, a round icon or a
/// track: the tile's own fill on a page, and on a tile the nested one. A
/// block nested in a tile takes the tile's fill again, by day and at night.
Color catchGroundFill(CatchTokens tokens, CatchGround ground) =>
    switch (ground) {
      CatchGround.ground ||
      CatchGround.nested ||
      CatchGround.night ||
      CatchGround.nightNested => tokens.tile,
      CatchGround.tile || CatchGround.nightTile => tokens.nested,
      CatchGround.colour => CatchTokens.editorialWhite.withValues(
        alpha: GeneratedCatchOpacityTokens.onColour,
      ),
    };
