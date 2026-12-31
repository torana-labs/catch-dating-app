import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

void _ignore(Object? value) {}
void _open() {}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPickerField,
  path: '[Core primitives]/Inputs',
)
Widget catchPickerFieldContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchPickerField',
    contractId: 'catch.field.picker',
    states: const ['empty', 'filled', 'clearable', 'open', 'error', 'locked'],
    children: [
      const WidgetbookContractStateCard(
        label: 'empty',
        child: CatchPickerField(label: 'Place', text: null, onOpen: _open),
      ),
      WidgetbookContractStateCard(
        label: 'filled',
        child: CatchPickerField(
          label: 'Place',
          text: 'Lantern Lane, second floor, past the bookshop on the corner',
          icon: CatchIcons.location,
          onOpen: _open,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'clearable',
        child: CatchPickerField(
          label: 'Place',
          text: 'Lantern Lane',
          optional: true,
          onOpen: _open,
          onClear: _open,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'open',
        child: CatchPickerField(
          label: 'Place',
          text: 'Lantern Lane',
          open: true,
          onOpen: _open,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'error',
        child: CatchPickerField(
          label: 'Place',
          text: null,
          error: 'Pick a place',
          onOpen: _open,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'locked',
        child: CatchPickerField(
          label: 'Place',
          text: 'Lantern Lane',
          onOpen: null,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchDateField,
  path: '[Core primitives]/Inputs',
)
Widget catchDateFieldContractStates(BuildContext context) {
  CatchDateField field(DateTime? value, {bool locked = false}) =>
      CatchDateField(
        label: 'Date',
        value: value,
        first: DateTime(2027),
        last: DateTime(2027, 12, 31),
        onChanged: locked ? null : _ignore,
      );
  return WidgetbookContractFrame(
    title: 'CatchDateField',
    contractId: 'catch.field.date',
    states: const ['empty', 'filled', 'locked'],
    children: [
      WidgetbookContractStateCard(label: 'empty', child: field(null)),
      WidgetbookContractStateCard(
        label: 'filled',
        child: field(DateTime(2027, 1, 2)),
      ),
      WidgetbookContractStateCard(
        label: 'locked',
        child: field(DateTime(2027, 1, 2), locked: true),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTimeField,
  path: '[Core primitives]/Inputs',
)
Widget catchTimeFieldContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchTimeField',
    contractId: 'catch.field.time',
    states: ['empty', 'filled', 'clearable'],
    children: [
      WidgetbookContractStateCard(
        label: 'empty',
        child: CatchTimeField(label: 'Starts', value: null, onChanged: _ignore),
      ),
      WidgetbookContractStateCard(
        label: 'filled',
        child: CatchTimeField(
          label: 'Starts',
          value: TimeOfDay(hour: 19, minute: 30),
          onChanged: _ignore,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'clearable',
        child: CatchTimeField(
          label: 'Ends',
          value: TimeOfDay(hour: 22, minute: 0),
          optional: true,
          onChanged: _ignore,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchDurationField,
  path: '[Core primitives]/Inputs',
)
Widget catchDurationFieldContractStates(BuildContext context) {
  CatchDurationField field(Duration? value) => CatchDurationField(
    label: 'How long',
    value: value,
    steps: const [
      Duration(minutes: 30),
      Duration(minutes: 90),
      Duration(hours: 2),
      Duration(days: 1),
    ],
    onChanged: _ignore,
  );
  return WidgetbookContractFrame(
    title: 'CatchDurationField',
    contractId: 'catch.field.duration',
    states: const ['empty', 'filled', 'off-step'],
    children: [
      WidgetbookContractStateCard(label: 'empty', child: field(null)),
      WidgetbookContractStateCard(
        label: 'filled',
        child: field(const Duration(days: 1)),
      ),
      WidgetbookContractStateCard(
        label: 'off-step',
        child: field(const Duration(minutes: 75)),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchChoiceField,
  path: '[Core primitives]/Inputs',
)
Widget catchChoiceFieldContractStates(BuildContext context) {
  const lengths = [
    CatchSelectionMenuItem(value: 60, label: '1 hour'),
    CatchSelectionMenuItem(value: 90, label: '1½ hours'),
    CatchSelectionMenuItem(
      value: 120,
      label: '2 hours, with room for the slowest group to finish',
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchChoiceField',
    contractId: 'catch.field.choice',
    states: const ['empty', 'filled', 'long-words', 'long-list', 'locked'],
    children: [
      const WidgetbookContractStateCard(
        label: 'empty',
        child: CatchChoiceField<int>(
          label: 'Length',
          value: null,
          options: lengths,
          onChanged: _ignore,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'filled',
        child: CatchChoiceField<int>(
          label: 'Length',
          value: 90,
          options: lengths,
          onChanged: _ignore,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'long-words · clearable',
        child: CatchChoiceField<int>(
          label: 'Length',
          value: 120,
          options: lengths,
          optional: true,
          onChanged: _ignore,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'long-list · opens with a search',
        child: CatchChoiceField<int>(
          label: 'Room',
          value: 7,
          options: [
            for (var room = 1; room <= 40; room++)
              CatchSelectionMenuItem(value: room, label: 'Room $room'),
          ],
          pinned: const [1, 2],
          onChanged: _ignore,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'locked',
        child: CatchChoiceField<int>(
          label: 'Length',
          value: 60,
          options: lengths,
          onChanged: null,
        ),
      ),
    ],
  );
}
