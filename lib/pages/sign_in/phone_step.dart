import 'package:catch_dating_app/pages/sign_in/auth_form_keys.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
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

/// The dial code in the sign-in phone field: it opens the country list.
class PhoneCountryCodePicker extends StatelessWidget {
  const PhoneCountryCodePicker({
    super.key,
    required this.countryCode,
    required this.onChanged,
    this.enabled = true,
    this.embedded = false,
  });

  final String countryCode;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);

    final picker = CountryCodePicker(
      enabled: enabled,
      initialSelection: countryIsoForDialCode(countryCode),
      onChanged: (code) {
        final dialCode = code.dialCode;
        if (dialCode == null || dialCode.isEmpty) return;
        onChanged(dialCode);
      },
      showFlagMain: true,
      showFlagDialog: true,
      showDropDownButton: true,
      favorite: supportedCountryPickerFavorites,
      textStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      dialogTextStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      searchStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      headerTextStyle: CatchTextStyles.sectionTitle(context, color: t.ink),
      dialogBackgroundColor: t.surface,
      backgroundColor: t.surface,
      barrierColor: CatchTokens.editorialBlack.withValues(
        alpha: CatchOpacity.mutedBorder,
      ),
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      boxDecoration: BoxDecoration(
        color: t.surface,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        borderRadius: BorderRadius.circular(CatchRadius.md),
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        border: Border.all(color: t.line),
      ),
      searchDecoration: legacy.InputDecoration(
        hintText: context.l10n.authSearchCountryHint,
        hintStyle: CatchTextStyles.bodyLead(context, color: t.ink2),
        filled: true,
        fillColor: t.raised,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        border: legacy.OutlineInputBorder(
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderSide: BorderSide(color: t.line),
        ),
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        enabledBorder: legacy.OutlineInputBorder(
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderSide: BorderSide(color: t.line),
        ),
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        focusedBorder: legacy.OutlineInputBorder(
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderSide: BorderSide(color: t.primary),
        ),
      ),
      closeIcon: Icon(CatchIcons.close, color: t.ink2),
      padding: CatchInsets.inlineHorizontal,
      margin: CatchInsets.countryCodeFlagMargin,
      flagWidth: CatchSpacing.s6,
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      flagDecoration: BoxDecoration(
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        borderRadius: BorderRadius.circular(CatchRadius.xs),
      ),
      builder: embedded
          ? (selected) => Padding(
              padding: CatchInsets.authCountryCodeChipMargin,
              // The website's phone chip (CatchFieldPhone): the dial code in a
              // grey block inside the field, at the number's size, with a
              // chevron that says it opens.
              child: Center(
                widthFactor: 1,
                child: SizedBox(
                  height: CatchStartupTokens.authCountryCodeChipHeight,
                  // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                  child: DecoratedBox(
                    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                    decoration: BoxDecoration(
                      color: t.tile,
                      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                      borderRadius: BorderRadius.circular(CatchRadius.xs),
                    ),
                    child: Padding(
                      padding: CatchInsets.authCountryCodeChip,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            selected?.dialCode ?? countryCode,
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
    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- country_code_picker still draws with SDK Material; remove once it moves to material_ui
    final bridgedPicker = legacy.Material(
      type: legacy.MaterialType.transparency,
      child: picker,
    );

    return ConstrainedBox(
      key: AuthFormKeys.countryCode,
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
