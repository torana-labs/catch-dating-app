import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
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
  CatchDurationField field(int? minutes) => CatchDurationField(
    label: 'How long',
    minutes: minutes,
    steps: const [30, 90, 120, 1440],
    onChanged: _ignore,
  );
  return WidgetbookContractFrame(
    title: 'CatchDurationField',
    contractId: 'catch.field.duration',
    states: const ['empty', 'filled', 'off-step'],
    children: [
      WidgetbookContractStateCard(label: 'empty', child: field(null)),
      WidgetbookContractStateCard(label: 'filled', child: field(1440)),
      WidgetbookContractStateCard(label: 'off-step', child: field(75)),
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
    states: const [
      'empty',
      'filled',
      'long-words',
      'long-list',
      'format-dot',
      'locked',
    ],
    children: [
      const WidgetbookContractStateCard(
        label: 'format-dot',
        child: CatchChoiceField<String>(
          label: 'Color',
          value: 'rose',
          options: [
            CatchSelectionMenuItem(
              value: 'rose',
              label: 'Rose',
              format: CatchFormat.games,
            ),
            CatchSelectionMenuItem(
              value: 'gold',
              label: 'Gold',
              format: CatchFormat.run,
            ),
          ],
          onChanged: _ignore,
        ),
      ),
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

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMultiChoiceField,
  path: '[Core primitives]/Inputs',
)
Widget catchMultiChoiceFieldContractStates(BuildContext context) {
  const stops = [
    CatchSelectionMenuItem(value: 'water', label: 'Water'),
    CatchSelectionMenuItem(value: 'photo', label: 'Photo spot'),
    CatchSelectionMenuItem(value: 'regroup', label: 'Regroup point'),
  ];
  final rooms = [
    for (var room = 1; room <= 40; room++)
      CatchSelectionMenuItem(value: 'room-$room', label: 'Room $room'),
  ];
  return WidgetbookContractFrame(
    title: 'CatchMultiChoiceField',
    contractId: 'catch.field.multi_choice',
    states: const ['in-view', 'long-list', 'empty', 'error', 'locked'],
    children: [
      for (final (state, values, options, error, locked) in [
        ('in-view', {'water', 'photo'}, stops, null, false),
        ('long-list', {'room-3', 'room-12'}, rooms, null, false),
        ('empty', <String>{}, rooms, null, false),
        ('error', <String>{}, stops, 'Pick at least one stop.', false),
        ('locked', {'water'}, stops, null, true),
      ])
        WidgetbookContractStateCard(
          label: state,
          child: CatchMultiChoiceField<String>(
            label: options == stops ? 'Stops' : 'Rooms',
            values: values,
            options: options,
            error: error,
            onChanged: locked ? null : (_) {},
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMultiChoiceSheet,
  path: '[Core primitives]/Sheets',
)
Widget catchMultiChoiceSheetContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchMultiChoiceSheet',
      contractId: 'catch.menu.multi_choice_sheet',
      states: const ['short-list', 'long-list'],
      children: [
        for (final (state, count) in const [
          ('short-list', 9),
          ('long-list', 40),
        ])
          WidgetbookContractStateCard(
            label: state,
            child: SizedBox(
              height: WidgetbookPreviewLayout.profileSheetPreviewHeight,
              child: CatchMultiChoiceSheet<int>(
                title: 'Rooms',
                values: const {3, 7},
                options: [
                  for (var room = 1; room <= count; room++)
                    CatchSelectionMenuItem(value: room, label: 'Room $room'),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchControlField,
  path: '[Core primitives]/Inputs',
)
Widget catchControlFieldContractStates(BuildContext context) {
  final days = CatchStack(
    direction: CatchStackDirection.row,
    gap: CatchStackGap.g8,
    children: [
      for (final (weekday, day) in const [
        ('Sat', '12'),
        ('Sun', '13'),
        ('Mon', '14'),
      ])
        CatchChoiceTile(
          variant: CatchChoiceTileVariant.day,
          contractExemption: 'Catalog-only days.',
          title: weekday,
          subtitle: day,
          selected: day == '13',
          onTap: _open,
        ),
    ],
  );
  return WidgetbookContractFrame(
    title: 'CatchControlField',
    contractId: 'catch.field.labeled_control',
    states: const ['rest', 'optional', 'help', 'error'],
    children: [
      WidgetbookContractStateCard(
        label: 'rest',
        child: CatchControlField(label: 'Day', child: days),
      ),
      WidgetbookContractStateCard(
        label: 'optional',
        child: CatchControlField(label: 'Day', optional: true, child: days),
      ),
      WidgetbookContractStateCard(
        label: 'help',
        child: CatchControlField(
          label: 'Day',
          help: 'You can change it until a guest books.',
          child: days,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'error',
        child: CatchControlField(
          label: 'Day',
          error: 'Pick a day',
          child: days,
        ),
      ),
    ],
  );
}
