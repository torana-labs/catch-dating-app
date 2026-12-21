import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_control_surface.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
// The country picker that catch_platform adapts still builds the SDK's
// deprecated Material widgets, so its search field takes the SDK's
// InputDecoration and its tap target needs an SDK Material ancestor. Drop this
// import once that package moves to material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    as legacy
    show InputDecoration, Material, MaterialType, OutlineInputBorder;
import 'package:material_ui/material_ui.dart';

/// Builds the country picker inside a [CatchFieldCountryCodePicker] from the
/// [look] the field resolves.
typedef CatchFieldCountryCodePickerBuilder =
    Widget Function(BuildContext context, CatchFieldCountryCodePickerLook look);

/// Draws a closed country picker for the chosen country's [dialCode], such as
/// "+91", with its [flag] when the picker stands alone.
typedef CatchFieldCountryCodeClosedBuilder =
    Widget Function({required String dialCode, ImageProvider? flag});

/// The dial code of a phone field: it shows the chosen country and opens the
/// country list, with search, to change it.
///
/// The field draws; the country list comes from a third-party picker that
/// catch_platform adapts through [pickerBuilder], so catch_ui takes no dependency on
/// it. The field resolves every color, text style, decoration and size the
/// picker draws with into a [CatchFieldCountryCodePickerLook], gives the picker
/// the SDK Material ancestor it needs, and frames it.
///
/// [embedded] draws the website's phone chip (`CatchFieldPhone`): the dial
/// code in a grey block inside the field, at the number's size, with a chevron
/// that says it opens. Otherwise the picker stands alone on a control surface
/// as wide as a country name: the flag, the dial code and the same chevron.
/// Disabled, it ignores taps and mutes its text and chevron, as other disabled
/// fields do.
class CatchFieldCountryCodePicker extends StatelessWidget {
  const CatchFieldCountryCodePicker({
    super.key,
    required this.searchHint,
    required this.pickerBuilder,
    this.enabled = true,
    this.embedded = false,
  });

  /// The list's search line, such as "Search countries".
  final String searchHint;

  /// Builds the country picker from the look this field resolves.
  final CatchFieldCountryCodePickerBuilder pickerBuilder;

  final bool enabled;

  /// Whether the picker sits inside a phone field as its grey chip.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final look = CatchFieldCountryCodePickerLook._resolve(
      context,
      searchHint: searchHint,
      embedded: embedded,
      enabled: enabled,
    );

    // The picker's own InkWell asserts an SDK Material ancestor. Drawn
    // through the look's closed builder, that InkWell opens the list whether
    // or not the picker is enabled, so a disabled field ignores taps itself.
    final bridgedPicker = IgnorePointer(
      ignoring: !enabled,
      child: legacy.Material(
        type: legacy.MaterialType.transparency,
        child: pickerBuilder(context, look),
      ),
    );

    return ConstrainedBox(
      constraints: embedded
          ? const BoxConstraints(minHeight: CatchField.mdControlHeight)
          : const BoxConstraints(
              minWidth: CatchLayout.countryCodeSelectorWidth,
              minHeight: CatchField.mdControlHeight,
            ),
      child: embedded
          ? bridgedPicker
          : CatchControlSurface(
              enabled: enabled,
              padding: EdgeInsets.zero,
              child: bridgedPicker,
            ),
    );
  }
}

/// What a [CatchFieldCountryCodePicker] gives its country picker to draw
/// with: text styles, colors, decorations, sizes and the closed state that
/// stands in for the picker's own.
@immutable
class CatchFieldCountryCodePickerLook {
  const CatchFieldCountryCodePickerLook._({
    required this.textStyle,
    required this.dialogTextStyle,
    required this.searchStyle,
    required this.headerTextStyle,
    required this.dialogBackgroundColor,
    required this.backgroundColor,
    required this.barrierColor,
    required this.boxDecoration,
    required this.searchDecoration,
    required this.closeIcon,
    required this.padding,
    required this.margin,
    required this.flagWidth,
    required this.flagDecoration,
    required this.closed,
  });

  factory CatchFieldCountryCodePickerLook._resolve(
    BuildContext context, {
    required String searchHint,
    required bool embedded,
    required bool enabled,
  }) {
    final t = CatchTokens.of(context);
    final ink = enabled ? t.ink : t.ink3;
    final body = CatchTextStyles.bodyLead(context, color: t.ink);
    final closedText = CatchTextStyles.bodyLead(context, color: ink);
    final chevron = Icon(CatchIcons.expand, size: CatchIconSize.sm, color: ink);
    const flagMargin = CatchInsets.countryCodeFlagMargin;
    const flagWidth = CatchSpacing.s6;
    const flagRadius = BorderRadius.all(Radius.circular(CatchRadius.xs));
    final searchBorder = legacy.OutlineInputBorder(
      borderRadius: BorderRadius.circular(CatchRadius.sm),
      borderSide: BorderSide(color: t.line),
    );
    return CatchFieldCountryCodePickerLook._(
      textStyle: closedText,
      dialogTextStyle: body,
      searchStyle: body,
      headerTextStyle: CatchTextStyles.sectionTitle(context, color: t.ink),
      dialogBackgroundColor: t.surface,
      backgroundColor: t.surface,
      barrierColor: CatchTokens.editorialBlack.withValues(
        alpha: CatchOpacity.mutedBorder,
      ),
      boxDecoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(CatchRadius.md),
        border: Border.all(color: t.line),
      ),
      searchDecoration: legacy.InputDecoration(
        hintText: searchHint,
        hintStyle: CatchTextStyles.bodyLead(context, color: t.ink2),
        filled: true,
        fillColor: t.raised,
        border: searchBorder,
        enabledBorder: searchBorder,
        focusedBorder: legacy.OutlineInputBorder(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          borderSide: BorderSide(color: t.primary),
        ),
      ),
      closeIcon: Icon(CatchIcons.close, color: t.ink2),
      padding: CatchInsets.inlineHorizontal,
      margin: flagMargin,
      flagWidth: flagWidth,
      flagDecoration: const BoxDecoration(borderRadius: flagRadius),
      closed: embedded
          ? ({required dialCode, flag}) => Padding(
              padding: CatchInsets.authCountryCodeChipMargin,
              child: Center(
                widthFactor: 1,
                child: SizedBox(
                  height: CatchStartupTokens.authCountryCodeChipHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: t.tile,
                      borderRadius: BorderRadius.circular(CatchRadius.xs),
                    ),
                    child: Padding(
                      padding: CatchInsets.authCountryCodeChip,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dialCode,
                            style: CatchTextStyles.fieldRowValue(
                              context,
                              color: ink,
                            ),
                          ),
                          gapW2,
                          chevron,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
          // Inset like the other boxed controls' content.
          : ({required dialCode, flag}) => Padding(
              padding: CatchControlMetrics.contentPadding(
                CatchControlSurfaceSize.md,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (flag != null)
                    Padding(
                      padding: flagMargin,
                      child: ClipRRect(
                        borderRadius: flagRadius,
                        child: Image(image: flag, width: flagWidth),
                      ),
                    ),
                  Text(dialCode, style: closedText),
                  gapW2,
                  chevron,
                ],
              ),
            ),
    );
  }

  /// The closed picker's dial-code text, muted when the picker is disabled.
  final TextStyle textStyle;

  /// A country row's text in the open list.
  final TextStyle dialogTextStyle;

  /// The search line's text.
  final TextStyle searchStyle;

  /// The open list's title.
  final TextStyle headerTextStyle;

  final Color dialogBackgroundColor;
  final Color backgroundColor;

  /// The scrim behind the open list.
  final Color barrierColor;

  /// The open list's card.
  final BoxDecoration boxDecoration;

  /// The search line's field, in the SDK type the picker takes.
  final legacy.InputDecoration searchDecoration;

  /// The open list's close glyph.
  final Icon closeIcon;

  final EdgeInsetsGeometry padding;

  /// Space around a flag.
  final EdgeInsetsGeometry margin;

  final double flagWidth;
  final BoxDecoration flagDecoration;

  /// Draws the closed picker in place of the picker's own: the grey chip when
  /// embedded, otherwise the flag, the dial code and the chevron. Both mute
  /// their text and chevron when the picker is disabled.
  final CatchFieldCountryCodeClosedBuilder closed;
}
