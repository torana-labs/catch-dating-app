import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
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
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchChip',
    contractId: 'catch.chip',
    states: const [
      'selectable-resting',
      'selectable-selected',
      'selectable-disabled',
      'selectable-focused',
      'selectable-accented',
      'selectable-with-leading',
      'removable',
      'truncated',
      'choice-single',
      'choice-multiple',
      'choice-disabled',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'checked choices · single / multiple / disabled',
        child: WidgetbookContractWrap(
          children: [
            CatchChip.choice(
              label: 'Single',
              selected: true,
              mode: CatchChipMode.single,
              onPressed: widgetbookNoop,
            ),
            CatchChip.choice(
              label: 'Multiple',
              selected: true,
              mode: CatchChipMode.multiple,
              onPressed: widgetbookNoop,
            ),
            const CatchChip.choice(
              label: 'Disabled',
              selected: false,
              mode: CatchChipMode.multiple,
              onPressed: null,
            ),
          ],
        ),
      ),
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
              enabled: false,
              onChanged: _ignoreBool,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selectable options',
        description: 'Optional accent and leading icon stay semantic.',
        child: WidgetbookContractWrap(
          children: [
            CatchChip.selectable(
              label: 'Accent',
              selected: true,
              accent: t.like,
              onChanged: _ignoreBool,
            ),
            CatchChip.selectable(
              label: 'With icon',
              selected: false,
              leading: Icon(CatchIcons.like),
              onChanged: _ignoreBool,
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
            CatchChip.removable(
              label: 'Rooftop',
              leading: Icon(CatchIcons.location),
              onRemove: widgetbookNoop,
            ),
            CatchChip.removable(
              label: 'Disabled',
              enabled: false,
              onRemove: widgetbookNoop,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'truncated',
        description: 'A long label takes a second line in a narrow place.',
        child: WidgetbookContractWrap(
          children: [
            const SizedBox(
              width: WidgetbookPreviewLayout.chipTruncationWidth,
              child: CatchChip.choice(
                label: 'Here for the music and the food',
                selected: false,
                mode: CatchChipMode.multiple,
                onPressed: widgetbookNoop,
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
  final t = CatchTokens.of(context);
  const options = [
    CatchOption(value: 'all', label: 'All'),
    CatchOption(value: 'going', label: 'Going'),
    CatchOption(value: 'hosting', label: 'Hosting'),
  ];
  return WidgetbookContractFrame(
    title: 'CatchChoiceInput',
    contractId: 'catch.chip.field',
    states: const [
      'single-select',
      'multi-select',
      'selected',
      'disabled',
      'semantic-keys',
      'allow-empty-selection',
      'retain-final-selection',
      'wrapped',
      'label-free',
      'described-selected',
      'described-unselected',
      'described-disabled',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'single · retains selection',
        child: CatchChoiceInput<String>(
          values: values,
          itemLabelBuilder: (value) => value,
          selected: const {'English'},
          mode: CatchChipMode.single,
          onChanged: (_) {},
        ),
      ),
      WidgetbookContractStateCard(
        label: 'multiple · may clear',
        child: CatchChoiceInput<String>(
          values: values,
          itemLabelBuilder: (value) => value,
          selected: const {'English', 'Hindi'},
          mode: CatchChipMode.multiple,
          allowEmptySelection: true,
          itemKeyBuilder: (value) => ValueKey('preview-choice-$value'),
          onChanged: (_) {},
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: CatchChoiceInput<String>(
          values: values,
          itemLabelBuilder: (value) => value,
          selected: const {'Hindi'},
          mode: CatchChipMode.multiple,
          onChanged: null,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selected / unselected',
        child: CatchChoiceInput<String>.described(
          values: const ['open', 'invite'],
          selected: {'open'},
          onChanged: (_) {},
          itemLabelBuilder: (value) =>
              value == 'open' ? 'Open capacity' : 'Invite only',
          itemSubtitleBuilder: (value) => value == 'open'
              ? 'Anyone eligible can book until capacity.'
              : 'Only people with the invite code can book.',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: CatchChoiceInput<String>.described(
          values: const ['standard'],
          selected: {'standard'},
          onChanged: null,
          itemLabelBuilder: (_) => 'Standard',
          itemSubtitleBuilder: (_) =>
              'Refunds step down as the event approaches.',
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
