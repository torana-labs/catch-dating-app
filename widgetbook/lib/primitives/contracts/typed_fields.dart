import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _rupee = CatchCurrency(code: 'INR', symbol: '₹');
const _yen = CatchCurrency(code: 'JPY', symbol: '¥', decimals: 0);

void _ignore(Object? value) {}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTextField,
  path: '[Core primitives]/Inputs',
)
Widget catchTextFieldContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchTextField',
    contractId: 'catch.field.text',
    states: ['line', 'paragraph', 'optional', 'help', 'error', 'locked'],
    children: [
      WidgetbookContractStateCard(
        label: 'line',
        child: CatchTextField(
          label: 'Name',
          value: 'Lantern Lane quiz',
          onChanged: _ignore,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'paragraph · optional',
        child: CatchTextField.paragraph(
          label: "What it's like",
          optional: true,
          example: 'Two rounds, then food together',
          value: '',
          onChanged: _ignore,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'help · handle',
        child: CatchTextField(
          label: 'Instagram',
          help: 'Guests see this on your page.',
          mode: CatchTextFieldMode.handle,
          value: 'lanternlane',
          onChanged: _ignore,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'error',
        child: CatchTextField(
          label: 'Booking page',
          error: 'Paste the whole link, starting with https://',
          mode: CatchTextFieldMode.web,
          value: 'lanternlane',
          onChanged: _ignore,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'locked',
        child: CatchTextField(
          label: 'Name',
          value: 'Lantern Lane quiz',
          onChanged: null,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchNumberField,
  path: '[Core primitives]/Inputs',
)
Widget catchNumberFieldContractStates(BuildContext context) {
  CatchNumberField field(
    num? value, {
    int decimals = 0,
    String? error,
    bool locked = false,
  }) => CatchNumberField(
    label: 'Distance',
    unit: 'km',
    value: value,
    decimals: decimals,
    error: error,
    onChanged: locked ? null : _ignore,
  );
  return WidgetbookContractFrame(
    title: 'CatchNumberField',
    contractId: 'catch.field.number',
    states: const ['empty', 'filled', 'decimal', 'signed', 'error', 'locked'],
    children: [
      WidgetbookContractStateCard(label: 'empty', child: field(null)),
      WidgetbookContractStateCard(label: 'filled', child: field(12)),
      WidgetbookContractStateCard(
        label: 'decimal',
        child: field(5.5, decimals: 1),
      ),
      const WidgetbookContractStateCard(
        label: 'signed',
        child: CatchNumberField(
          label: 'Temperature',
          unit: '°C',
          signed: true,
          value: -4,
          onChanged: _ignore,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'error',
        child: field(0, error: 'Must be more than 0'),
      ),
      WidgetbookContractStateCard(
        label: 'locked',
        child: field(12, locked: true),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMoneyField,
  path: '[Core primitives]/Inputs',
)
Widget catchMoneyFieldContractStates(BuildContext context) {
  CatchMoneyField field(
    int? amount, {
    CatchCurrency currency = _rupee,
    String? error,
    bool locked = false,
  }) => CatchMoneyField(
    label: 'Price per place',
    currency: currency,
    amount: amount,
    error: error,
    onChanged: locked ? null : _ignore,
  );
  return WidgetbookContractFrame(
    title: 'CatchMoneyField',
    contractId: 'catch.field.money',
    states: const ['empty', 'filled', 'no-decimals', 'error', 'locked'],
    children: [
      WidgetbookContractStateCard(
        label: 'empty · error',
        child: field(null, error: 'Add a price, or 0 if it is free'),
      ),
      WidgetbookContractStateCard(label: 'filled', child: field(49950)),
      WidgetbookContractStateCard(
        label: 'no-decimals',
        child: field(1200, currency: _yen),
      ),
      WidgetbookContractStateCard(
        label: 'locked',
        child: field(49900, locked: true),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchFormScope,
  path: '[Core primitives]/Inputs',
)
Widget catchFormScopeContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchFormScope',
    contractId: 'catch.field.form_scope',
    states: ['scoped'],
    children: [
      WidgetbookContractStateCard(
        label: 'scoped · the name stops at 20 letters, the places at 40',
        child: CatchFormScope(
          limits: {
            'name': CatchFieldLimits(maxLength: 20),
            'places': CatchFieldLimits(min: 1, max: 40),
          },
          child: CatchStack(
            children: [
              CatchTextField(
                field: 'name',
                label: 'Name',
                value: 'Lantern Lane quiz',
                onChanged: _ignore,
              ),
              CatchStepperField(
                field: 'places',
                title: 'Places',
                value: 40,
                onChanged: _ignore,
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPhoneField,
  path: '[Core primitives]/Inputs',
)
Widget catchPhoneFieldContractStates(BuildContext context) {
  CatchPhoneField field(String number, {String? error, bool locked = false}) =>
      CatchPhoneField(
        label: 'Phone',
        number: number,
        dialCode: '+91',
        country: 'IN',
        countries: const [
          CatchSelectionMenuItem(value: 'IN', label: 'India (+91)'),
          CatchSelectionMenuItem(value: 'NP', label: 'Nepal (+977)'),
        ],
        countryLabel: 'Country code',
        example: 'Mobile number',
        error: error,
        onChanged: locked ? null : _ignore,
        onCountry: _ignore,
      );
  return WidgetbookContractFrame(
    title: 'CatchPhoneField',
    contractId: 'catch.field.phone',
    states: const ['empty', 'filled', 'error', 'locked'],
    children: [
      WidgetbookContractStateCard(label: 'empty', child: field('')),
      WidgetbookContractStateCard(label: 'filled', child: field('9800000003')),
      WidgetbookContractStateCard(
        label: 'error',
        child: field('98', error: "That number doesn't look right."),
      ),
      WidgetbookContractStateCard(
        label: 'locked',
        child: field('9800000003', locked: true),
      ),
    ],
  );
}
