import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchChip,
  path: '[Core primitives]/Selection',
)
Widget catchChipContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchChip',
    contractId: 'catch.chip',
    states: const [
      'selectable-resting',
      'selectable-selected',
      'selectable-disabled',
      'selectable-focused',
      'removable',
      'truncated',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'selectable states',
        description: 'Resting, selected, and disabled shown side by side.',
        child: WidgetbookContractWrap(
          children: [
            CatchChip.selectable(
              label: 'Resting',
              selected: false,
              onChanged: _ignoreBool,
            ),
            CatchChip.selectable(
              label: 'Selected',
              selected: true,
              onChanged: _ignoreBool,
            ),
            CatchChip.selectable(
              label: 'Disabled',
              selected: false,
              onChanged: null,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selectable-focused',
        description:
            'Use keyboard traversal to inspect the semantic focus ring.',
        child: CatchChip.selectable(
          label: 'Keyboard focus target',
          selected: false,
          onChanged: _ignoreBool,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'removable',
        description: 'One full-chip removal action; disabled is visibly inert.',
        child: WidgetbookContractWrap(
          children: [
            CatchChip.removable(label: 'Rooftop', onRemove: widgetbookNoop),
            CatchChip.removable(label: 'Disabled', onRemove: null),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'truncated',
        description: 'A long label takes a second line in a narrow place.',
        child: WidgetbookContractWrap(
          children: [
            SizedBox(
              width: WidgetbookPreviewLayout.chipTruncationWidth,
              child: CatchChip.selectable(
                label: 'Here for the music and the food',
                selected: false,
                onChanged: _ignoreBool,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchChoiceInput,
  path: '[Core primitives]/Inputs',
)
Widget catchChoiceInputContractStates(BuildContext context) {
  const values = ['English', 'Hindi', 'Tamil', 'Marathi'];
  return WidgetbookContractFrame(
    title: 'CatchChoiceInput',
    contractId: 'catch.chip.field',
    states: const ['multi-select', 'selected', 'disabled', 'wrapped'],
    children: [
      WidgetbookContractStateCard(
        label: 'multi-select',
        child: CatchChoiceInput<String>(
          values: values,
          itemLabelBuilder: (value) => value,
          selected: const {'English', 'Hindi'},
          onChanged: (_) {},
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: CatchChoiceInput<String>(
          values: values,
          itemLabelBuilder: (value) => value,
          selected: const {'Hindi'},
          onChanged: null,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchChoiceTile,
  path: '[Core primitives]/Selection',
)
Widget catchChoiceTileContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchChoiceTile',
    contractId: 'catch.option_card',
    states: const ['default', 'selected', 'focused', 'disabled-by-null-action'],
    children: [
      WidgetbookContractStateCard(
        label: 'default',
        child: _OptionWidth(
          child: CatchChoiceTile(
            variant: CatchChoiceTileVariant.tile,
            title: 'Casual',
            onTap: widgetbookNoop,
            subtitle: 'Low commitment attendance with flexible arrival.',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selected',
        child: _OptionWidth(
          child: CatchChoiceTile(
            variant: CatchChoiceTileVariant.tile,
            title: 'Curated',
            selected: true,
            onTap: widgetbookNoop,
            subtitle: 'Host approves each request before the event.',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'focused',
        description:
            'Use keyboard traversal to inspect the semantic focus ring.',
        child: _OptionWidth(
          child: CatchChoiceTile(
            variant: CatchChoiceTileVariant.tile,
            title: 'Keyboard focus target',
            onTap: widgetbookNoop,
            subtitle: 'The focus border is thicker without changing layout.',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled-by-null-action',
        child: const _OptionWidth(
          child: CatchChoiceTile(
            variant: CatchChoiceTileVariant.tile,
            title: 'Application only',
            subtitle: 'Visible but not currently selectable.',
          ),
        ),
      ),
    ],
  );
}

void _ignoreBool(bool _) {}

class _OptionWidth extends StatelessWidget {
  const _OptionWidth({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: WidgetbookPreviewLayout.standardContractWidth,
      child: child,
    );
  }
}
