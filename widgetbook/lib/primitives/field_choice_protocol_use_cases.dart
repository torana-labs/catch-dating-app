import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Single-choice disclosure protocol',
  type: CatchFieldChoicePickedNotification,
  path: '[Core primitives]/Fields',
)
Widget fieldChoiceDisclosureProtocol(BuildContext context) {
  var selected = 'Morning';
  return StatefulBuilder(
    builder: (context, setState) => WidgetbookCatalogFrame(
      title: 'Single-choice disclosure',
      catalogId: 'catch.field.choice_picked_notification',
      children: [
        CatchField<String>.control(
          copy: catchFieldCopy(context.l10n),
          title: 'Preferred time',
          disclosureMode: CatchFieldMode.localExpanded,
          body: selected,
          child: CatchChoiceInput<String>(
            values: const ['Morning', 'Evening'],
            itemLabelBuilder: (value) => value,
            selected: {selected},
            mode: CatchChipMode.single,
            autoClose: true,
            onChanged: (values) => setState(() => selected = values.single),
          ),
        ),
        CatchField<String>.optionCards(
          copy: catchFieldCopy(context.l10n),
          title: 'Time details',
          values: const ['Morning', 'Evening'],
          itemTitleBuilder: (value) => value,
          itemDescriptionBuilder: (value) => value == 'Morning'
              ? 'Start your day together.'
              : 'Meet after the working day.',
          selected: selected,
          disclosureMode: CatchFieldMode.localExpanded,
          onChanged: (value) => setState(() => selected = value),
        ),
      ],
    ),
  );
}
