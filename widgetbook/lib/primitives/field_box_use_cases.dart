import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Field box states',
  type: CatchFieldBoxLayout,
  path: '[Core primitives]/Fields',
)
Widget fieldBoxLayoutStates(BuildContext context) {
  final copy = catchFieldCopy(context.l10n);
  return WidgetbookCatalogFrame(
    title: 'Field box',
    catalogId: 'catch.field.box_layout',
    children: [
      for (final (label, states, support) in const [
        ('At rest', <WidgetState>{}, 'Helper text sits under the box.'),
        ('Focused or open', {WidgetState.focused}, null),
        ('Error', {WidgetState.error}, 'Choose a location.'),
        ('Disabled', {WidgetState.disabled}, null),
      ])
        CatchFieldBoxLayout(
          copy: copy.label,
          label: label,
          states: states,
          supportText: support,
          leading: CatchIcon(CatchIcons.location),
          child: const CatchText('Riverside'),
        ),
      CatchFieldBoxLayout.open(
        copy: copy.label,
        label: 'No box of its own',
        supportText: 'The control under the label brings its own shape.',
        child: const CatchText('Riverside'),
      ),
      // A typed and a picked value, which draw through the same box.
      CatchTextField(label: 'Name', value: 'Trivia night', onChanged: (_) {}),
      CatchPickerField(label: 'Location', text: 'Riverside', onOpen: () {}),
    ],
  );
}
