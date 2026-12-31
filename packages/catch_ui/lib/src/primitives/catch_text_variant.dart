import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_fonts.dart';
import 'package:flutter/widgets.dart';

/// The system's text roles: the 22 type roles of
/// `GeneratedCatchTypeRoleTokens`, in their order, then the three responsive
/// roles that change size with the size class.
///
/// `@catch/web-ui` names the same 25 in kebab case (`display-hero`,
/// `page-title`). Pick a role, never a size: the role carries size, line
/// height, weight, tracking and family.
enum CatchTextVariant {
  displayHero,
  displayXl,
  displayLg,
  displayTitle,
  displaySection,
  displaySm,
  displayXs,
  bodyLead,
  bodyInput,
  body,
  bodySmall,
  bodyMeta,
  bodyTopBarStatus,
  titleBar,
  titleRow,
  titleTopBar,
  labelButton,
  labelAction,
  labelKicker,
  labelTopBarContext,
  labelBadge,
  labelCode,

  /// 38 on compact, 48 on medium, 64 on expanded.
  pageTitle,

  /// 24 on compact and medium, 30 on expanded.
  sectionTitle,

  /// 48 on compact, 64 on medium, 96 on expanded.
  hero;

  /// The role's metrics at [sizeClass], from the generated type tokens.
  TextStyle metrics(CatchWindowSize sizeClass) => switch (this) {
    displayHero => GeneratedCatchTypeRoleTokens.displayHero,
    displayXl => GeneratedCatchTypeRoleTokens.displayXl,
    displayLg => GeneratedCatchTypeRoleTokens.displayLg,
    displayTitle => GeneratedCatchTypeRoleTokens.displayTitle,
    displaySection => GeneratedCatchTypeRoleTokens.displaySection,
    displaySm => GeneratedCatchTypeRoleTokens.displaySm,
    displayXs => GeneratedCatchTypeRoleTokens.displayXs,
    bodyLead => GeneratedCatchTypeRoleTokens.bodyLead,
    // A row's title, its value and its second line take the platform's own
    // list sizes, 17 and 15 in the apps, so every list and form reads at two
    // sizes.
    bodyInput => CatchPlatformTokens.typography.fieldValue,
    body => GeneratedCatchTypeRoleTokens.body,
    bodySmall => CatchPlatformTokens.typography.secondary,
    bodyMeta => GeneratedCatchTypeRoleTokens.bodyMeta,
    bodyTopBarStatus => GeneratedCatchTypeRoleTokens.bodyTopBarStatus,
    titleBar => GeneratedCatchTypeRoleTokens.titleBar,
    titleRow => CatchPlatformTokens.typography.name,
    titleTopBar => GeneratedCatchTypeRoleTokens.titleTopBar,
    labelButton => GeneratedCatchTypeRoleTokens.labelButton,
    labelAction => GeneratedCatchTypeRoleTokens.labelAction,
    labelKicker => GeneratedCatchTypeRoleTokens.labelKicker,
    labelTopBarContext => GeneratedCatchTypeRoleTokens.labelTopBarContext,
    labelBadge => GeneratedCatchTypeRoleTokens.labelBadge,
    labelCode => GeneratedCatchTypeRoleTokens.labelCode,
    pageTitle => switch (sizeClass) {
      CatchWindowSize.compact =>
        GeneratedCatchTypeVariantTokens.pageTitleCompact,
      CatchWindowSize.medium => GeneratedCatchTypeVariantTokens.pageTitleMedium,
      CatchWindowSize.expanded =>
        GeneratedCatchTypeVariantTokens.pageTitleExpanded,
    },
    sectionTitle => switch (sizeClass) {
      CatchWindowSize.compact =>
        GeneratedCatchTypeVariantTokens.sectionTitleCompact,
      CatchWindowSize.medium =>
        GeneratedCatchTypeVariantTokens.sectionTitleMedium,
      CatchWindowSize.expanded =>
        GeneratedCatchTypeVariantTokens.sectionTitleExpanded,
    },
    hero => switch (sizeClass) {
      CatchWindowSize.compact => GeneratedCatchTypeVariantTokens.heroCompact,
      CatchWindowSize.medium => GeneratedCatchTypeVariantTokens.heroMedium,
      CatchWindowSize.expanded => GeneratedCatchTypeVariantTokens.heroExpanded,
    },
  };

  /// Whether the role is set in the display voice (Archivo). The responsive
  /// roles always resolve to display roles.
  bool get isDisplay => switch (this) {
    displayHero ||
    displayXl ||
    displayLg ||
    displayTitle ||
    displaySection ||
    displaySm ||
    displayXs ||
    pageTitle ||
    sectionTitle ||
    hero => true,
    _ => false,
  };

  /// The role's style at [sizeClass] in [register], with no colour: Archivo
  /// through [CatchFonts.voice] for display roles and the platform function
  /// family through [CatchFonts.sans] for the rest, as `CatchTextStyles` sets
  /// them.
  ///
  /// In [CatchRegister.quiet] (Host, and Admin on the web) the display roles
  /// take the platform font at 600 in steps that do not grow with the size
  /// class: section headings at the row title's size ([titleRow], 17), other
  /// headings in the Host bar title style ([titleTopBar], 20), 28 for page
  /// titles and numbers, 38 for the largest lines, with tabular figures from
  /// 28 up. Every other role is the same in both registers, except in lists on
  /// Android ([_androidListStyle]).
  ///
  /// [inList] is for the title of a list row. Android sets those lighter than
  /// a title that stands alone, such as a ticket's or a notice's, which keeps
  /// its weight in the guest app.
  TextStyle style(
    CatchWindowSize sizeClass, {
    CatchRegister register = CatchRegister.app,
    bool inList = false,
  }) {
    final quiet = register == CatchRegister.quiet;
    if (quiet || inList || this == bodySmall) {
      final android = _androidListStyle;
      if (android != null) return android;
    }
    if (quiet && isDisplay) return _quietStyle;
    final role = metrics(sizeClass);
    if (isDisplay) {
      return CatchFonts.voice(
        fontSize: role.fontSize!,
        height: role.height!,
        fontWeight: role.fontWeight!,
        letterSpacing: role.letterSpacing!,
      );
    }
    return CatchFonts.sans(
      fontSize: role.fontSize!,
      height: role.height!,
      fontWeight: role.fontWeight!,
      letterSpacing: role.letterSpacing!,
    );
  }

  /// Lists on Android are set as Android does: a 16 regular title over
  /// a 14 line, under a 14 medium heading. Null for every other role, and on
  /// Apple platforms.
  TextStyle? get _androidListStyle {
    if (CatchPlatformTokens.usesAppleMetrics) return null;
    final role = switch (this) {
      sectionTitle => GeneratedCatchTypeQuietTokens.androidHeading,
      titleRow || bodyInput => GeneratedCatchTypeQuietTokens.androidRow,
      bodySmall => GeneratedCatchTypeQuietTokens.androidSecond,
      _ => null,
    };
    return role == null
        ? null
        : CatchFonts.sans(
            fontSize: role.fontSize!,
            height: role.height!,
            fontWeight: role.fontWeight!,
            letterSpacing: role.letterSpacing!,
          );
  }

  /// A display role in the quiet register. A section heading takes the row
  /// title's size and other headings the bar title's; titles and numbers step
  /// to 28 and 38.
  TextStyle get _quietStyle => switch (this) {
    // A heading is the size of the rows under it; its ink sets it apart.
    sectionTitle => titleRow.style(CatchWindowSize.compact),
    displaySm ||
    displaySection ||
    displayXs => titleTopBar.style(CatchWindowSize.compact),
    displayTitle ||
    pageTitle => _quietFigures(GeneratedCatchTypeQuietTokens.title),
    _ => _quietFigures(GeneratedCatchTypeQuietTokens.line),
  };

  static TextStyle _quietFigures(TextStyle role) => CatchFonts.sans(
    fontSize: role.fontSize!,
    height: role.height!,
    fontWeight: role.fontWeight!,
    letterSpacing: role.letterSpacing!,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// A text colour by meaning. [inherit] takes the ink of the ground behind the
/// text. `@catch/web-ui` names the same eight.
enum CatchTextTone {
  inherit,
  primary,
  secondary,
  tertiary,
  success,
  warning,
  danger,
  info;

  /// The colour for this tone, or null for [inherit].
  Color? color(CatchTokens tokens) => switch (this) {
    inherit => null,
    primary => tokens.ink,
    secondary => tokens.ink2,
    tertiary => tokens.ink3,
    // The status tones read the system roles, not the older success,
    // warning and danger aliases P7 deletes (the same colours).
    success => tokens.deepMint,
    warning => tokens.deepYellow,
    danger => tokens.deepCoral,
    info => tokens.deepIndigo,
  };
}
