import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchButton,
  path: '[Core primitives]/Actions',
)
Widget catchButtonContractStates(BuildContext context) {
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchButton',
    contractId: 'catch.button',
    states: const [
      'default',
      'pressed',
      'hovered',
      'focused',
      'disabled',
      'loading',
      'full-width',
      'with-icon',
      'large-text',
      'reduced-motion',
      'command',
      'floating-label',
      'floating-label-with-icon',
      'floating-label-with-value',
      'floating-with-count',
      'floating-focused',
      'floating-semantic-label',
      'floating-text-scale-reflow',
      'text-primary',
      'text-neutral',
      'text-danger',
      'text-disabled',
      'text-custom-color',
      'text-custom-padding',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'text-primary / text-neutral / text-danger / text-disabled',
        child: WidgetbookContractWrap(
          children: [
            for (final tone in CatchButtonTone.values)
              CatchButton.text(
                label: 'Retry',
                tone: tone,
                onPressed: widgetbookNoop,
              ),
            const CatchButton.text(label: 'Disabled', onPressed: null),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'text-custom-color / text-custom-padding',
        child: CatchButton.text(
          label: 'Inline action',
          onPressed: widgetbookNoop,
          foregroundColor: t.primary,
          padding: const EdgeInsets.all(CatchSpacing.s3),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'command',
        child: CatchButton.command(
          label: 'Sort: Last seen',
          trailing: Icon(CatchIcons.expand),
          onPressed: () {},
        ),
      ),
      WidgetbookContractStateCard(
        label: 'default',
        child: WidgetbookContractWrap(
          children: [
            CatchButton(label: 'Continue', onPressed: widgetbookNoop),
            CatchButton(
              label: 'Secondary',
              variant: CatchButtonVariant.secondary,
              onPressed: widgetbookNoop,
            ),
            CatchButton(
              label: 'Quiet',
              variant: CatchButtonVariant.quiet,
              onPressed: widgetbookNoop,
            ),
            CatchButton(
              label: 'Danger',
              variant: CatchButtonVariant.danger,
              onPressed: widgetbookNoop,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'pressed / hovered',
        description: 'Hover or press this target to review transient overlays.',
        child: CatchButton(
          label: 'Interactive target',
          accentColor: t.like,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'focused',
        description:
            'Use keyboard traversal to inspect the semantic focus ring.',
        child: CatchButton(
          label: 'Keyboard focus target',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: const CatchButton(label: 'Unavailable', onPressed: null),
      ),
      WidgetbookContractStateCard(
        label: 'loading',
        child: CatchButton(
          label: 'Joining',
          status: CatchButtonStatus.loading,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'full-width',
        child: CatchButton(
          label: 'Create event',
          fullWidth: true,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-icon',
        child: CatchButton(
          label: 'Add to calendar',
          leading: Icon(CatchIcons.addToCalendar),
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'large-text',
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: CatchButton(
            label: 'Review every submitted response',
            fullWidth: true,
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'reduced-motion',
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: CatchButton(label: 'Continue', onPressed: widgetbookNoop),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating-label',
        child: CatchButton.floating(
          label: '24 places',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating-label-with-icon',
        child: CatchButton.floating(
          icon: CatchIcons.filters,
          label: 'Filters',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating-label-with-value',
        child: CatchButton.floating(
          icon: CatchIcons.map,
          label: 'Map',
          value: '12 events',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating-with-count',
        child: CatchButton.floating(
          icon: CatchIcons.filters,
          label: 'Filters',
          count: 3,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating-focused',
        description:
            'Use keyboard traversal to inspect the semantic focus ring.',
        child: CatchButton.floating(
          icon: CatchIcons.filters,
          label: 'Keyboard focus target',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating-semantic-label',
        child: CatchButton.floating(
          icon: CatchIcons.list,
          label: 'List',
          semanticsLabel: 'Show list view',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating-text-scale-reflow',
        child: SizedBox(
          width: WidgetbookPreviewLayout.compactControlWidth,
          child: CatchButton.floating(
            icon: CatchIcons.filters,
            label: 'Very specific active filters',
            count: 12,
            onPressed: widgetbookNoop,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchButtonContentRow,
  path: '[Core primitives]/Actions',
)
Widget catchButtonLabelContractStates(BuildContext context) {
  final t = CatchTokens.of(context);
  final textStyle = CatchTextStyles.buttonMd(context);

  return WidgetbookContractFrame(
    title: 'CatchButtonContentRow',
    contractId: 'catch.button.label',
    states: const ['label', 'with-icon', 'full-width'],
    children: [
      WidgetbookContractStateCard(
        label: 'label / icon',
        child: WidgetbookContractWrap(
          children: [
            CatchButtonContentRow(
              label: 'Continue',
              color: t.primary,
              textStyle: textStyle,
            ),
            CatchButtonContentRow(
              label: 'Add to calendar',
              color: t.ink,
              leading: Icon(CatchIcons.addToCalendar),
              textStyle: textStyle,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'full-width bounded label',
        child: SizedBox(
          width: WidgetbookPreviewLayout.fullWidthButtonWidth,
          child: CatchButtonContentRow(
            label: 'Very long call to action label',
            color: t.primary,
            leading: Icon(CatchIcons.spark),
            fullWidth: true,
            textStyle: textStyle,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchLoadingIndicator,
  path: '[Core primitives]/Actions',
)
Widget catchButtonLoadingDotsContractStates(BuildContext context) {
  final t = CatchTokens.of(context);

  return WidgetbookCatalogFrame(
    title: 'CatchLoadingIndicator.dots',
    catalogId: 'core.widgets.catch_loading_indicator',
    children: [
      WidgetbookContractStateCard(
        label: 'dot tones',
        child: WidgetbookContractWrap(
          children: [
            CatchLoadingIndicator.dots(color: t.primary),
            const CatchLoadingIndicator.dots(color: CatchTokens.editorialWhite),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchIconAction,
  path: '[Core primitives]/Actions',
)
Widget catchIconButtonContractStates(BuildContext context) {
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchIconAction',
    contractId: 'catch.icon_button',
    states: const [
      'default',
      'active',
      'focused',
      'disabled',
      'bordered',
      'float',
      'plain',
      'counted',
      'toolbar',
      'glyph-emphasis',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'toolbar',
        child: CatchIconAction.toolbar(
          icon: CatchIcons.close,
          tooltip: 'Close',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'glyph-emphasis',
        child: WidgetbookContractWrap(
          children: [
            for (final emphasis in CatchIconActionEmphasis.values)
              CatchIconAction.icon(
                icon: CatchIcons.bookmark,
                tooltip: 'Save',
                active: true,
                emphasis: emphasis,
                onPressed: widgetbookNoop,
              ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'default / bordered',
        child: WidgetbookContractWrap(
          children: [
            CatchIconAction.icon(
              icon: CatchIcons.search,
              onPressed: widgetbookNoop,
            ),
            CatchIconAction.icon(
              icon: CatchIcons.notifications,
              onPressed: widgetbookNoop,
            ),
            CatchIconAction.icon(
              icon: CatchIcons.share,
              onPressed: widgetbookNoop,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'active',
        child: CatchIconAction.icon(
          icon: CatchIcons.success,
          active: true,
          accent: t.like,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'focused',
        description:
            'Use keyboard traversal to inspect the semantic focus ring.',
        child: CatchIconAction.icon(
          icon: CatchIcons.search,
          tooltip: 'Keyboard focus target',
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: CatchIconAction.icon(
          icon: CatchIcons.close,
          status: CatchIconActionStatus.disabled,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'float',
        child: WidgetbookContractPhotoPanel(
          child: CatchIconAction.icon(
            icon: CatchIcons.close,
            variant: CatchIconActionVariant.float,
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'plain',
        child: CatchIconAction.icon(
          icon: CatchIcons.filters,
          variant: CatchIconActionVariant.plain,
          onPressed: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'counted / zero / overflow',
        child: WidgetbookContractWrap(
          children: [
            CatchIconAction.counted(
              icon: CatchIcons.notifications,
              count: 0,
              tooltip: 'Notifications',
              onPressed: widgetbookNoop,
            ),
            CatchIconAction.counted(
              icon: CatchIcons.notifications,
              count: 3,
              tooltip: 'Notifications, 3 unread',
              onPressed: widgetbookNoop,
            ),
            CatchIconAction.counted(
              icon: CatchIcons.notifications,
              count: 124,
              tooltip: 'Notifications, 124 unread',
              onPressed: widgetbookNoop,
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchChoiceButton,
  path: '[Core primitives]/Selection',
)
Widget catchChoiceButtonContractStates(BuildContext context) {
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchChoiceButton',
    contractId: 'catch.chip.field.segmented_button',
    states: const ['selected', 'unselected', 'mono', 'operational', 'summary'],
    children: [
      WidgetbookContractStateCard(
        label: 'summary',
        child: CatchChoiceButton<int>(
          option: const CatchOption(value: 1, label: 'Returning 148'),
          selected: true,
          variant: CatchChoiceInputVariant.summary,
          onTap: () {},
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selected',
        child: CatchChoiceButton<String>(
          option: const CatchOption(value: 'all', label: 'All'),
          selected: true,
          selectedRule: t.ink,
          variant: CatchChoiceInputVariant.label,
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'unselected',
        child: CatchChoiceButton<String>(
          option: const CatchOption(value: 'saved', label: 'Saved'),
          selected: false,
          selectedRule: t.ink,
          variant: CatchChoiceInputVariant.label,
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'mono',
        child: CatchChoiceButton<String>(
          option: const CatchOption(value: 'nearby', label: 'Nearby'),
          selected: true,
          selectedRule: t.primary,
          variant: CatchChoiceInputVariant.mono,
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'operational',
        child: CatchChoiceButton<String>(
          option: CatchOption(
            value: 'room',
            label: 'Room',
            icon: CatchIcons.grid,
          ),
          selected: true,
          selectedRule: t.ink,
          variant: CatchChoiceInputVariant.operational,
          onTap: widgetbookNoop,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchNavigationButton,
  path: '[Core primitives]/Navigation',
)
Widget catchNavigationButtonContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchNavigationButton',
    contractId: 'catch.tab_bar.button',
    states: const [
      'selected',
      'unselected',
      'badge',
      'pressed',
      'hovered',
      'focused',
      'preview',
      'retained-selection',
    ],
    children: [
      for (final status in [
        CatchNavigationButtonStatus.preview,
        CatchNavigationButtonStatus.retainedSelection,
      ])
        WidgetbookContractStateCard(
          label: status.name,
          child: SizedBox(
            width: WidgetbookPreviewLayout.compactItemWidth,
            height: CatchLayout.tabBarExtent,
            child: CatchNavigationButton<String>.sharedIndicator(
              item: widgetbookContractTabItems[0],
              status: status,
              showSelectedLabel: false,
              onTap: widgetbookNoop,
            ),
          ),
        ),
      WidgetbookContractStateCard(
        label: 'button states',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: WidgetbookPreviewLayout.compactItemWidth,
              height: CatchLayout.tabBarExtent,
              child: CatchNavigationButton<String>.sharedIndicator(
                item: widgetbookContractTabItems[0],
                status: CatchNavigationButtonStatus.selected,
                showSelectedLabel: true,
                onTap: widgetbookNoop,
              ),
            ),
            const SizedBox(width: CatchSpacing.s4),
            SizedBox(
              width: WidgetbookPreviewLayout.compactItemWidth,
              height: CatchLayout.tabBarExtent,
              child: CatchNavigationButton<String>.sharedIndicator(
                item: widgetbookContractTabItems[1],
                status: CatchNavigationButtonStatus.unselected,
                showSelectedLabel: true,
                onTap: widgetbookNoop,
              ),
            ),
            const SizedBox(width: CatchSpacing.s4),
            SizedBox(
              width: WidgetbookPreviewLayout.compactItemWidth,
              height: CatchLayout.tabBarExtent,
              child: CatchNavigationButton<String>.sharedIndicator(
                item: widgetbookContractTabItems[2],
                status: CatchNavigationButtonStatus.selected,
                showSelectedLabel: true,
                onTap: widgetbookNoop,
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
  type: CatchAnswerInput,
  path: '[Core primitives]/Selection',
)
Widget catchAnswerInputContractStates(BuildContext context) {
  const replies = [
    CatchOption(value: 'yes', label: 'Yes'),
    CatchOption(value: 'maybe', label: 'Maybe'),
    CatchOption(value: 'no', label: 'No'),
  ];
  const long = [
    CatchOption(value: 'here', label: 'Here already'),
    CatchOption(value: 'way', label: 'On the way'),
    CatchOption(value: 'late', label: 'Running late'),
    CatchOption(value: 'not', label: 'Not coming'),
  ];
  void answer(String value) {}

  return WidgetbookContractFrame(
    title: 'CatchAnswerInput',
    contractId: 'catch.chip.field.answer',
    states: const [
      'unanswered',
      'answered',
      'locked',
      'shared-width',
      'two-lines',
      'row-end',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'unanswered',
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: CatchAnswerInput<String>(
            options: replies,
            value: null,
            onChanged: answer,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'answered',
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: CatchAnswerInput<String>(
            options: replies,
            value: 'maybe',
            onChanged: answer,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'locked',
        description: 'The given answer stays clear; the others fade.',
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: CatchAnswerInput<String>(
            options: replies,
            value: 'yes',
            onChanged: null,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'shared-width',
        description: 'In a field the buttons share the width.',
        child: CatchControlField(
          label: 'Dinner',
          child: CatchAnswerInput<String>(
            options: replies,
            value: 'yes',
            onChanged: answer,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'two-lines',
        child: CatchControlField(
          label: 'Arrival',
          child: CatchAnswerInput<String>(
            options: long,
            value: 'way',
            onChanged: answer,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'row-end',
        child: CatchIndexRow(
          title: 'Meera Joshi',
          subtitle: 'Booked on Tuesday',
          onTap: null,
          end: CatchRowEnd.answer(
            options: replies,
            value: 'yes',
            onChanged: answer,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchToolRow,
  path: '[Core primitives]/Actions',
)
Widget catchToolRowContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchToolRow',
    contractId: 'catch.button.tool_row',
    states: const ['tools', 'with-filter-chip', 'two-lines'],
    children: [
      WidgetbookContractStateCard(
        label: 'tools',
        child: CatchToolRow(
          children: [
            CatchToolButton(
              label: 'Newest first',
              icon: CatchIcons.sort,
              onPressed: widgetbookNoop,
            ),
            CatchToolButton(
              label: 'Filters',
              icon: CatchIcons.filters,
              onPressed: widgetbookNoop,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-filter-chip',
        description: 'The view on the left, a one-tap filter after it.',
        child: CatchToolRow(
          children: [
            CatchToolMenu<String>(
              label: 'Households',
              items: const [
                CatchMenuItem(value: 'people', label: 'People'),
                CatchMenuItem(value: 'households', label: 'Households'),
              ],
              onSelected: (_) {},
            ),
            CatchChip.selectable(
              label: 'No reply',
              selected: false,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'two-lines',
        child: SizedBox(
          width: WidgetbookPreviewLayout.compactItemWidth * 2,
          child: CatchToolRow(
            children: [
              CatchToolButton(
                label: 'Stop picking',
                icon: CatchIcons.close,
                onPressed: widgetbookNoop,
              ),
              CatchToolButton(
                label: 'Pick all',
                icon: CatchIcons.selected,
                onPressed: widgetbookNoop,
              ),
              CatchToolButton(
                label: 'Filters',
                icon: CatchIcons.filters,
                count: 2,
                onPressed: widgetbookNoop,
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
  type: CatchToolButton,
  path: '[Core primitives]/Actions',
)
Widget catchToolButtonContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchToolButton',
    contractId: 'catch.button.tool',
    states: const ['default', 'counted', 'disabled', 'loading'],
    children: [
      for (final (state, count, onPressed, status) in [
        ('default', 0, widgetbookNoop, CatchButtonStatus.idle),
        ('counted', 2, widgetbookNoop, CatchButtonStatus.idle),
        ('disabled', 0, null, CatchButtonStatus.idle),
        ('loading', 0, widgetbookNoop, CatchButtonStatus.loading),
      ])
        WidgetbookContractStateCard(
          label: state,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: CatchToolButton(
              label: 'Filters',
              icon: CatchIcons.filters,
              count: count,
              status: status,
              onPressed: onPressed,
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchToolMenu,
  path: '[Core primitives]/Actions',
)
Widget catchToolMenuContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchToolMenu',
    contractId: 'catch.button.tool_menu',
    states: const ['closed'],
    children: [
      WidgetbookContractStateCard(
        label: 'closed',
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: CatchToolMenu<String>(
            label: 'People',
            items: const [
              CatchMenuItem(value: 'people', label: 'People'),
              CatchMenuItem(value: 'households', label: 'Households'),
            ],
            onSelected: (_) {},
          ),
        ),
      ),
    ],
  );
}
