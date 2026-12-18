import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchToolbarButton,
  path: '[Core primitives]/Navigation',
)
Widget catchToolbarButtonContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchToolbarButton',
    contractId: 'catch.top_bar.labelled_control',
    states: const ['selector', 'action', 'disabled', 'large-text'],
    children: [
      WidgetbookContractStateCard(
        label: 'selector',
        child: WidgetbookContractTopBarFrame(child: _selectorBar(context)),
      ),
      WidgetbookContractStateCard(
        label: 'action',
        child: CatchToolbarButton.action(
          label: 'Create event',
          semanticLabel: 'Create event',
          tooltip: 'Create event',
          icon: CatchIcons.add,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: Wrap(
          spacing: CatchToolbarMetrics.gap,
          runSpacing: CatchToolbarMetrics.gap,
          children: [
            CatchToolbarButton.selector(
              label: 'Mumbai',
              semanticLabel: 'Choose Mumbai',
              tooltip: 'Choose city',
              icon: CatchIcons.location,
              onPressed: null,
            ),
            CatchToolbarButton.action(
              label: 'Create event',
              semanticLabel: 'Create event',
              tooltip: 'Create event',
              icon: CatchIcons.add,
              onPressed: null,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'large-text',
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: Builder(
            builder: (context) =>
                WidgetbookContractTopBarFrame(child: _selectorBar(context)),
          ),
        ),
      ),
    ],
  );
}

Widget _selectorBar(BuildContext context) => CatchTopBar(
  variant: CatchTopBarVariant.tabHome,
  title: 'Explore',
  actions: [
    const _ToolbarSelectorPreview(),
    CatchIconAction.toolbar(
      icon: CatchIcons.bookmark,
      tooltip: 'Saved events',
      onPressed: widgetbookNoop,
    ),
  ],
  search: CatchTopBarSearch(
    copy: catchSearchFieldCopy(context.l10n),
    placeholder: 'Search events',
    tooltip: 'Search events',
  ),
);

/// A city selector held to the production picker's width.
class _ToolbarSelectorPreview extends StatelessWidget {
  const _ToolbarSelectorPreview();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 132),
    child: CatchToolbarButton.selector(
      label: 'Mumbai',
      semanticLabel: 'Choose Mumbai',
      tooltip: 'Choose city',
      icon: CatchIcons.location,
      onPressed: widgetbookNoop,
    ),
  );
}
