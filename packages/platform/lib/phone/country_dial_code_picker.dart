import 'package:catch_ui/catch_ui.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter/widgets.dart';

/// A phone field's dial code, with the world's countries to pick from.
///
/// It adapts country_code_picker inside a [CatchFieldCountryCodePicker]: the
/// field draws and resolves the look, and this adapter hands that look and the
/// caller's data to the third-party picker, so catch_ui never depends on it.
/// [countryIso] picks the starting country, [favorites] pins ISO codes to the
/// top of the list, [searchHint] is the list's search line, and [onChanged]
/// receives the dial code of the country the reader picks, never an empty one.
/// The field draws the closed state, with its own chevron, through the look's
/// closed builder; the package draws only the open list.
class CountryDialCodePicker extends StatelessWidget {
  const CountryDialCodePicker({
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

  final String searchHint;
  final ValueChanged<String> onChanged;
  final List<String> favorites;
  final bool enabled;

  /// Whether the picker sits inside a phone field as its grey chip.
  final bool embedded;

  @override
  Widget build(BuildContext context) => CatchFieldCountryCodePicker(
    searchHint: searchHint,
    enabled: enabled,
    embedded: embedded,
    pickerBuilder: (context, look) {
      return CountryCodePicker(
        enabled: enabled,
        initialSelection: countryIso,
        onChanged: (code) {
          final picked = code.dialCode;
          if (picked == null || picked.isEmpty) return;
          onChanged(picked);
        },
        showFlagMain: true,
        showFlagDialog: true,
        favorite: favorites,
        textStyle: look.textStyle,
        dialogTextStyle: look.dialogTextStyle,
        searchStyle: look.searchStyle,
        headerTextStyle: look.headerTextStyle,
        dialogBackgroundColor: look.dialogBackgroundColor,
        backgroundColor: look.backgroundColor,
        barrierColor: look.barrierColor,
        boxDecoration: look.boxDecoration,
        searchDecoration: look.searchDecoration,
        closeIcon: look.closeIcon,
        padding: look.padding,
        margin: look.margin,
        flagWidth: look.flagWidth,
        flagDecoration: look.flagDecoration,
        // The field draws the closed state; the adapter hands it the chosen
        // country's dial code and the flag the package ships.
        builder: (selected) => look.closed(
          dialCode: selected?.dialCode ?? dialCode,
          flag: selected?.flagUri == null
              ? null
              : AssetImage(selected!.flagUri!, package: 'country_code_picker'),
        ),
      );
    },
  );
}
