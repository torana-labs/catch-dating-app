import 'package:catch_platform/phone/country_dial_code_picker.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _favorites = ['IN', 'NP'];

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchFieldCountryCodePicker,
  path: '[Core primitives]/Inputs',
)
Widget catchFieldCountryCodePickerContractStates(BuildContext context) {
  Widget picker({
    String dialCode = '+91',
    String countryIso = 'IN',
    bool embedded = true,
    bool enabled = true,
  }) => Align(
    alignment: AlignmentDirectional.centerStart,
    // The field draws; the platform adapter supplies the country list.
    child: CountryDialCodePicker(
      dialCode: dialCode,
      countryIso: countryIso,
      searchHint: 'Search countries',
      favorites: _favorites,
      embedded: embedded,
      enabled: enabled,
      onChanged: widgetbookIgnoreString,
    ),
  );

  return WidgetbookContractFrame(
    title: 'CatchFieldCountryCodePicker',
    contractId: 'catch.field.country_code_picker',
    states: const ['embedded', 'standalone', 'other-market', 'disabled'],
    children: [
      WidgetbookContractStateCard(label: 'embedded', child: picker()),
      WidgetbookContractStateCard(
        label: 'standalone',
        child: picker(embedded: false),
      ),
      WidgetbookContractStateCard(
        label: 'other-market',
        child: picker(dialCode: '+61', countryIso: 'AU'),
      ),
      // Disabled mutes the dial code and chevron in both variants.
      WidgetbookContractStateCard(
        label: 'disabled',
        child: CatchStack(
          children: [
            picker(enabled: false),
            picker(embedded: false, enabled: false),
          ],
        ),
      ),
    ],
  );
}
