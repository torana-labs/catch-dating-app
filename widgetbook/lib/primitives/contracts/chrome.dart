import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMenu,
  path: '[Core primitives]/Navigation',
)
Widget catchMenuContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchMenu',
    contractId: 'catch.menu',
    states: const [
      'default',
      'action-row',
      'choice-row',
      'choice-row-selected',
      'disabled-row',
      'danger-row',
      'with-icons',
      'with-sublabels',
      'sectioned',
      'scrolling',
      'compact-selection-sheet',
      'anchored-selection',
      'anchored-trigger',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'anchored-trigger',
        child: CatchMenu<String>.anchored(
          items: const [CatchMenuItem(value: 'share', label: 'Share')],
          builder: (context, controller, child) =>
              CatchButton.text(label: 'Open menu', onPressed: controller.open),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'panel rows',
        child: CatchMenu<String>(
          width: WidgetbookPreviewLayout.mediumComponentWidth,
          onSelected: (value, _) => widgetbookIgnoreString(value),
          items: [
            CatchMenuItem(
              value: 'share',
              label: 'Share card',
              sublabel: 'Send the event link',
              icon: CatchIcons.share,
            ),
            CatchMenuItem(
              value: 'going',
              label: 'Going',
              selected: true,
              variant: CatchMenuItemVariant.choice,
              icon: CatchIcons.success,
              startsSection: true,
            ),
            CatchMenuItem(
              value: 'host-only',
              label: 'Host controls',
              enabled: false,
              icon: CatchIcons.locked,
            ),
            CatchMenuItem(
              value: 'remove',
              label: 'Remove from event',
              danger: true,
              icon: CatchIcons.delete,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'command overflow',
        child: CatchActionMenu<String>(
          tooltip: 'More actions',
          onSelected: widgetbookIgnoreString,
          items: [
            CatchActionMenuItem(
              value: 'share',
              label: 'Share',
              icon: CatchIcons.share,
            ),
            CatchActionMenuItem(
              value: 'report',
              label: 'Report',
              sublabel: 'Send to safety',
              icon: CatchIcons.flag,
            ),
            CatchActionMenuItem(
              value: 'block',
              label: 'Block',
              icon: CatchIcons.block,
              isDestructive: true,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'adaptive selection',
        description:
            'Open on compact and wider viewports to compare sheet and anchor.',
        child: CatchSelectionMenu<String>.control(
          title: 'Sort customers',
          subtitle: 'Choose how customers are ordered.',
          tooltip: 'Sort customers',
          value: 'last-seen',
          items: const [
            CatchSelectionMenuItem(value: 'last-seen', label: 'Last seen'),
            CatchSelectionMenuItem(
              value: 'most-attended',
              label: 'Most attended',
            ),
            CatchSelectionMenuItem(value: 'name', label: 'Name'),
          ],
          labelBuilder: (item) => 'Sort: ${item.label}',
          onSelected: widgetbookIgnoreString,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchCollapsedHeaderTitle,
  path: '[Core primitives]/Navigation',
)
Widget catchCollapsedSliverTitleContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchCollapsedHeaderTitle',
    contractId: 'catch.top_bar.collapsed_sliver_title',
    states: ['collapsed', 'mid-scroll', 'expanded', 'no-settings'],
    children: [
      WidgetbookContractStateCard(
        label: 'collapsed',
        child: _CollapsedTitleFrame(title: 'Sundowner 5K', currentExtent: 56),
      ),
      WidgetbookContractStateCard(
        label: 'mid-scroll',
        child: _CollapsedTitleFrame(title: 'Sundowner 5K', currentExtent: 72),
      ),
      WidgetbookContractStateCard(
        label: 'expanded',
        child: _CollapsedTitleFrame(title: 'Sundowner 5K', currentExtent: 160),
      ),
      WidgetbookContractStateCard(
        label: 'no-settings',
        child: _CollapsedTitleFrame(
          title: 'Standalone preview title',
          currentExtent: null,
        ),
      ),
    ],
  );
}

class _CollapsedTitleFrame extends StatelessWidget {
  const _CollapsedTitleFrame({
    required this.title,
    required this.currentExtent,
  });

  final String title;
  final double? currentExtent;

  @override
  Widget build(BuildContext context) {
    Widget titleWidget = CatchCollapsedHeaderTitle(title: title);

    final extent = currentExtent;
    if (extent != null) {
      titleWidget = FlexibleSpaceBarSettings(
        toolbarOpacity: 1,
        minExtent: 56,
        maxExtent: 160,
        currentExtent: extent,
        child: titleWidget,
      );
    }

    return SizedBox(
      width: WidgetbookPreviewLayout.standardContractWidth,
      child: CatchSurface(
        padding: CatchSurfacePadding.none,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s4),
          child: SizedBox(
            height: WidgetbookPreviewLayout.navigationBarHeight,
            child: Align(alignment: Alignment.centerLeft, child: titleWidget),
          ),
        ),
      ),
    );
  }
}
