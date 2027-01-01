import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/components/catch_search_sheet.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:material_ui/material_ui.dart';

/// The dial code of a phone field: a grey chip inside the field, at the
/// number's size, with a chevron that says it opens the country list.
///
/// It is the website's phone chip (`CatchFieldPhone`). The caller names the
/// [countries], in the app's language, each with its dial code as a search
/// term; the list is a [CatchSearchSheet]. Disabled, the chip ignores taps and
/// mutes its text and chevron, as other disabled fields do.
class CatchFieldCountryCodePicker extends StatelessWidget {
  const CatchFieldCountryCodePicker({
    super.key,
    required this.title,
    required this.dialCode,
    required this.country,
    required this.countries,
    required this.searchHint,
    required this.noMatches,
    required this.onChanged,
    this.pinned = const [],
  });

  /// Names the list, and the chip to a screen reader, such as "Country code".
  final String title;

  /// What the chip shows, such as "+91".
  final String dialCode;

  /// The chosen country, one of [countries], by the caller's own code for it.
  final String? country;
  final List<CatchSelectionMenuItem<String>> countries;
  final String searchHint;
  final String noMatches;

  /// Receives the picked country's code. Null disables the chip.
  final ValueChanged<String>? onChanged;

  /// The countries most people want, over the rest.
  final List<String> pinned;

  Future<void> _open(BuildContext context) async {
    final picked = await showCatchSearchSheet<String>(
      context: context,
      title: title,
      searchHint: searchHint,
      noMatches: noMatches,
      items: countries,
      value: country,
      pinned: pinned,
    );
    if (picked != null && picked != country) onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final enabled = onChanged != null;
    final ink = enabled ? t.ink : t.ink3;
    final name = countries
        .where((item) => item.value == country)
        .firstOrNull
        ?.label;
    final open = enabled ? () => _open(context) : null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: title,
      value: name ?? dialCode,
      onTap: open,
      excludeSemantics: true,
      child: CatchPressSurface(
        onTap: open,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(CatchRadius.sm)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CatchField.mdControlHeight,
          ),
          child: Padding(
            padding: CatchInsets.authCountryCodeChipMargin,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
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
                        Icon(
                          CatchIcons.expand,
                          size: CatchIconSize.sm,
                          color: ink,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
