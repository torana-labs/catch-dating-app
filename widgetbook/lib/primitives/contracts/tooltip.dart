import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTooltip,
  path: '[Core primitives]/Feedback',
)
Widget catchTooltipContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchTooltip',
    contractId: 'catch.tooltip',
    states: const ['announced', 'silent', 'empty', 'night'],
    children: [
      WidgetbookContractStateCard(
        label: 'announced',
        description:
            'Hover or long-press the star. A screen reader hears the hint '
            'with the mark.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchTooltip(
            message: 'Rate 4 stars',
            child: CatchIcon(CatchIcons.rating, size: CatchIconSize.lg),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'silent',
        description:
            'The control carries its own label, so only sighted users get '
            'the hint.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchTooltip(
            message: 'Edit review',
            mode: CatchTooltipMode.silent,
            child: CatchIcon(
              CatchIcons.edit,
              size: CatchIconSize.lg,
              label: 'Edit review',
            ),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'empty',
        description: 'An empty message draws the child alone.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchTooltip(
            message: '',
            child: CatchIcon(CatchIcons.search, size: CatchIconSize.lg),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description:
            'Hover or long-press the star: the bubble inverts with the theme.',
        child: CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchTooltip(
            message: 'Rate 2 stars',
            child: CatchIcon(CatchIcons.rating, size: CatchIconSize.lg),
          ),
        ),
      ),
    ],
  );
}
