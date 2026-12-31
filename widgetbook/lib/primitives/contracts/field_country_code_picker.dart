import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _countries = [
  CatchSelectionMenuItem(value: 'AU', label: 'Australia (+61)'),
  CatchSelectionMenuItem(value: 'CI', label: 'Côte d’Ivoire (+225)'),
  CatchSelectionMenuItem(value: 'IN', label: 'India (+91)'),
  CatchSelectionMenuItem(value: 'NP', label: 'Nepal (+977)'),
  CatchSelectionMenuItem(value: 'US', label: 'United States (+1)'),
];

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchFieldCountryCodePicker,
  path: '[Core primitives]/Inputs',
)
Widget catchFieldCountryCodePickerContractStates(BuildContext context) {
  Widget picker({
    String dialCode = '+91',
    String country = 'IN',
    bool enabled = true,
  }) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: CatchFieldCountryCodePicker(
      title: 'Country code',
      dialCode: dialCode,
      country: country,
      countries: _countries,
      pinned: const ['IN', 'NP'],
      searchHint: 'Search countries',
      noMatches: 'No country matches',
      onChanged: enabled ? widgetbookIgnoreString : null,
    ),
  );

  return WidgetbookContractFrame(
    title: 'CatchFieldCountryCodePicker',
    contractId: 'catch.field.country_code_picker',
    states: const ['enabled', 'other-market', 'disabled'],
    children: [
      WidgetbookContractStateCard(label: 'enabled', child: picker()),
      WidgetbookContractStateCard(
        label: 'other-market',
        child: picker(dialCode: '+61', country: 'AU'),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: picker(enabled: false),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSearchSheet,
  path: '[Core primitives]/Menus',
)
Widget catchSearchSheetContractStates(BuildContext context) {
  Widget sheet(List<CatchSelectionMenuItem<String>> items) => SizedBox(
    height: WidgetbookPreviewLayout.phoneSheetHeight,
    child: CatchSearchSheet<String>(
      title: 'Country code',
      searchHint: 'Search countries',
      noMatches: 'No country matches',
      items: items,
      value: 'AU',
      pinned: const ['IN', 'NP'],
    ),
  );
  return WidgetbookContractFrame(
    title: 'CatchSearchSheet',
    contractId: 'catch.menu.search_sheet',
    states: const ['pinned-and-chosen', 'long-names'],
    children: [
      WidgetbookContractStateCard(
        label: 'pinned-and-chosen · type to filter',
        child: sheet(_countries),
      ),
      WidgetbookContractStateCard(
        label: 'long-names',
        child: sheet(const [
          CatchSelectionMenuItem(
            value: 'AU',
            label: 'South Georgia & South Sandwich Islands (+500)',
            sublabel: 'A second line for what the name leaves out',
          ),
        ]),
      ),
    ],
  );
}
