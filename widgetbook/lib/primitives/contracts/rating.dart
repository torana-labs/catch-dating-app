import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

String _optionLabel(int stars) => 'Rate $stars stars';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRating,
  path: '[Core primitives]/Data display',
)
Widget catchRatingContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchRating',
    contractId: 'catch.rating',
    states: const ['score', 'labelled', 'empty', 'input', 'disabled', 'night'],
    children: [
      const WidgetbookContractStateCard(
        label: 'score',
        description:
            'A read-only score beside a review: small stars, filled in ink.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchRating(value: 4),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'labelled',
        description:
            'A score on its own line reads aloud as one image with its label.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchRating(
            value: 3,
            label: '3 out of 5',
            size: CatchRatingSize.md,
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'empty',
        description: 'No score yet: every star is empty.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchRating(value: 0, size: CatchRatingSize.md),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'input',
        description:
            'Five tappable stars; the stars up to the chosen one fill. Hover '
            'or long-press a star for its hint.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchRating.input(
            value: 4,
            onChanged: (_) {},
            optionLabel: _optionLabel,
            optionHint: (stars) => '$stars stars',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        description: 'While a review submits, the stars hold and ignore taps.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchRating.input(
            value: 2,
            enabled: false,
            onChanged: (_) {},
            optionLabel: _optionLabel,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description: 'Ink and empty stars invert with the theme.',
        child: CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchRating.input(
            value: 3,
            onChanged: (_) {},
            optionLabel: _optionLabel,
          ),
        ),
      ),
    ],
  );
}
