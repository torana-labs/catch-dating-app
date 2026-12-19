import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_control_surface.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:country_code_picker/country_code_picker.dart';
// country_code_picker still builds the SDK's deprecated Material widgets, so
// its search field takes the SDK's InputDecoration and its tap target needs an
// SDK Material ancestor. Drop this import once the package moves to
// material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    as legacy
    show InputDecoration, Material, MaterialType, OutlineInputBorder;
import 'package:material_ui/material_ui.dart';

/// The dial code of a phone field: it shows the chosen country and opens the
/// country list, with search, to change it.
///
/// [embedded] draws the website's phone chip (`CatchFieldPhone`): the dial
/// code in a grey block inside the field, at the number's size, with a chevron
/// that says it opens. Otherwise the picker stands alone on a control surface
/// as wide as a country name. The caller resolves its data: [countryIso] picks
/// the starting country, [favorites] pins countries to the top of the list,
/// [searchHint] is the list's search line, and [onChanged] receives the dial
/// code of the country the reader picks.
class CatchFieldCountryCodePicker extends StatelessWidget {
  const CatchFieldCountryCodePicker({
    super.key,
    required this.dialCode,
    required this.countryIso,
    required this.searchHint,
    required this.onChanged,
    this.favorites = const [],
    this.enabled = true,
    this.embedded = false,
  });

  /// The dial code shown until the list resolves its country, such as "+91".
  final String dialCode;

  /// The starting country's ISO code, such as "IN".
  final String countryIso;

  /// The list's search line, such as "Search countries".
  final String searchHint;

  /// Receives the picked country's dial code; never an empty one.
  final ValueChanged<String> onChanged;

  /// ISO codes pinned to the top of the list.
  final List<String> favorites;

  final bool enabled;

  /// Whether the picker sits inside a phone field as its grey chip.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);

    final picker = CountryCodePicker(
      enabled: enabled,
      initialSelection: countryIso,
      onChanged: (code) {
        final picked = code.dialCode;
        if (picked == null || picked.isEmpty) return;
        onChanged(picked);
      },
      showFlagMain: true,
      showFlagDialog: true,
      showDropDownButton: true,
      favorite: favorites,
      textStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      dialogTextStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      searchStyle: CatchTextStyles.bodyLead(context, color: t.ink),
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
        border: legacy.OutlineInputBorder(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          borderSide: BorderSide(color: t.line),
        ),
        enabledBorder: legacy.OutlineInputBorder(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          borderSide: BorderSide(color: t.line),
        ),
        focusedBorder: legacy.OutlineInputBorder(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          borderSide: BorderSide(color: t.primary),
        ),
      ),
      closeIcon: Icon(CatchIcons.close, color: t.ink2),
      padding: CatchInsets.inlineHorizontal,
      margin: CatchInsets.countryCodeFlagMargin,
      flagWidth: CatchSpacing.s6,
      flagDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CatchRadius.xs),
      ),
      builder: embedded
          ? (selected) => Padding(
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
                            selected?.dialCode ?? dialCode,
                            style: CatchTextStyles.fieldRowValue(
                              context,
                              color: t.ink,
                            ),
                          ),
                          gapW2,
                          Icon(
                            CatchIcons.expand,
                            size: CatchIconSize.sm,
                            color: t.ink,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );

    // The picker's own InkWell asserts an SDK Material ancestor.
    final bridgedPicker = legacy.Material(
      type: legacy.MaterialType.transparency,
      child: picker,
    );

    return ConstrainedBox(
      constraints: embedded
          ? const BoxConstraints(minHeight: CatchField.mdControlHeight)
          : const BoxConstraints(
              minWidth: CatchLayout.countryCodeSelectorWidth,
              minHeight: CatchField.mdControlHeight,
            ),
      child: embedded
          ? IgnorePointer(ignoring: !enabled, child: bridgedPicker)
          : CatchControlSurface(
              enabled: enabled,
              padding: EdgeInsets.zero,
              child: bridgedPicker,
            ),
    );
  }
}
