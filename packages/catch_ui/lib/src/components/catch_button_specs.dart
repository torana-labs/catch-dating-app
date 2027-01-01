part of 'catch_button.dart';

// What a button can be, and its sizes and colours by size and by variant.

/// D20 variants. `quiet` is the unboxed action; `light` is primary on a dark
/// ground until dark scopes carry their own primary.
enum CatchButtonVariant { primary, secondary, quiet, danger, light }

enum CatchButtonSize { sm, md, lg }

/// Retiring: both modes draw the button's 10 px corners; the D20 rename
/// removes it.
enum CatchButtonMode { pill, rounded }

enum CatchButtonStatus { idle, loading }

enum CatchButtonTone { primary, neutral, danger }

/// Meaning determines footer emphasis; features do not choose its paint.
enum CatchButtonEmphasis { dismiss, alternative, commit }

class _ButtonSizeSpec {
  const _ButtonSizeSpec({
    required this.height,
    required this.padding,
    required this.textStyle,
    required this.paddingY,
  });

  final double height;
  final double padding;
  final TextStyle Function(BuildContext context) textStyle;

  /// Space above and below the label. A two-line label still grows the
  /// button past [height].
  final double paddingY;

  /// The size of [label] on one line at the reader's text size.
  Size labelSize(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: textStyle(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }

  /// The chip a list row ends in ([CatchButton.row]).
  static const _ButtonSizeSpec row = _ButtonSizeSpec(
    height: CatchButtonTokens.rowHeight,
    padding: CatchButtonTokens.rowPaddingX,
    textStyle: _rowLabel,
    paddingY: CatchSpacing.s1,
  );

  // D20: S 32, M 40 and L 48; labels are 15/600, or 13/600 at S. S pads 4
  // above and below its label so one line paints 32, as D22 keeps it.
  static _ButtonSizeSpec from(CatchButtonSize size) => switch (size) {
    CatchButtonSize.sm => const _ButtonSizeSpec(
      height: CatchButtonTokens.smallHeight,
      padding: CatchButtonTokens.smallPaddingX,
      textStyle: _smallLabel,
      paddingY: CatchSpacing.s1,
    ),
    CatchButtonSize.md => const _ButtonSizeSpec(
      height: CatchButtonTokens.mediumHeight,
      padding: CatchButtonTokens.mediumPaddingX,
      textStyle: CatchTextStyles.buttonSm,
      paddingY: CatchSpacing.s2,
    ),
    CatchButtonSize.lg => const _ButtonSizeSpec(
      height: CatchButtonTokens.largeHeight,
      padding: CatchButtonTokens.largePaddingX,
      textStyle: CatchTextStyles.buttonMd,
      paddingY: CatchSpacing.s2,
    ),
  };
}

TextStyle _smallLabel(BuildContext context) =>
    CatchTextStyles.bodyS(context).copyWith(fontWeight: FontWeight.w600);

TextStyle _rowLabel(BuildContext context) =>
    CatchTextVariant.labelAction.style(CatchRootScope.sizeClassOf(context));

class _ButtonPalette {
  const _ButtonPalette({
    required this.background,
    required this.foreground,
    required this.border,
  });

  final Color background;
  final Color foreground;
  final Color border;

  _ButtonPalette copyWith({
    Color? background,
    Color? foreground,
    Color? border,
  }) {
    return _ButtonPalette(
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      border: border ?? this.border,
    );
  }

  /// The secondary button on a tile or a format-colour spotlight: white, with
  /// no outline; on a night tile, a faint cream fill. On the page it keeps its
  /// outline.
  _ButtonPalette secondaryOn(CatchGround ground, CatchTokens t) =>
      ground == CatchGround.nightTile
      ? copyWith(
          background: t.ink.withValues(alpha: CatchOpacity.tabBarPillFill),
          border: Colors.transparent,
        )
      : copyWith(
          background: CatchTokens.editorialWhite,
          foreground: CatchTokens.light.ink,
          border: Colors.transparent,
        );

  /// A row's chip: the tile fill, or the next surface up where the tile would
  /// sink into a dark page or into the tile the row stands on.
  factory _ButtonPalette.row(CatchGround ground, CatchTokens t) =>
      _ButtonPalette(
        background: switch (ground) {
          CatchGround.ground || CatchGround.nested => t.tile,
          CatchGround.tile ||
          CatchGround.colour ||
          CatchGround.night ||
          CatchGround.nightTile => t.nested,
        },
        foreground: t.ink,
        border: Colors.transparent,
      );

  static bool _isDarkTheme(CatchTokens t) =>
      ThemeData.estimateBrightnessForColor(t.bg) == Brightness.dark;

  static _ButtonPalette from(CatchButtonVariant variant, CatchTokens t) {
    return switch (variant) {
      CatchButtonVariant.primary => _ButtonPalette(
        background: t.primary,
        foreground: t.primaryInk,
        border: Colors.transparent,
      ),
      CatchButtonVariant.secondary => _ButtonPalette(
        background: Colors.transparent,
        foreground: t.ink,
        border: CatchBorder.resolve(t, CatchBorderRole.control).color,
      ),
      CatchButtonVariant.quiet => _ButtonPalette(
        background: Colors.transparent,
        foreground: t.ink,
        border: Colors.transparent,
      ),
      CatchButtonVariant.danger => _ButtonPalette(
        background: t.danger,
        // White on the dark theme's lighter danger red is 3.6:1, under the
        // 4.5:1 text floor; dark ink clears it. The web twin matches.
        foreground: _isDarkTheme(t) ? t.primaryInk : CatchTokens.editorialWhite,
        border: Colors.transparent,
      ),
      CatchButtonVariant.light => _ButtonPalette(
        background: CatchTokens.editorialWhite,
        foreground: CatchTokens.editorialLight.ink,
        border: Colors.transparent,
      ),
    };
  }
}
