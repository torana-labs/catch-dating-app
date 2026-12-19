import 'package:catch_tokens/catch_tokens.dart';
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
        child: _Sample(child: CatchRating(value: 4)),
      ),
      const WidgetbookContractStateCard(
        label: 'labelled',
        description:
            'A score on its own line reads aloud as one image with its label.',
        child: _Sample(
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
        child: _Sample(child: CatchRating(value: 0, size: CatchRatingSize.md)),
      ),
      WidgetbookContractStateCard(
        label: 'input',
        description:
            'Five tappable stars; the stars up to the chosen one fill. Hover '
            'or long-press a star for its hint.',
        child: _Sample(
          child: CatchRating.input(
            value: 4,
            onChanged: (_) {},
            optionLabelBuilder: _optionLabel,
            optionHintBuilder: (stars) => '$stars stars',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        description: 'While a review submits, the stars hold and ignore taps.',
        child: _Sample(
          child: CatchRating.input(
            value: 2,
            enabled: false,
            onChanged: (_) {},
            optionLabelBuilder: _optionLabel,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description: 'Ink and empty stars invert with the theme.',
        child: _Sample(
          night: true,
          child: CatchRating.input(
            value: 3,
            onChanged: (_) {},
            optionLabelBuilder: _optionLabel,
          ),
        ),
      ),
    ],
  );
}

/// A state sample in the catalog's theme, straight on its card and as wide
/// as it, so every card in the case shares one width. [night] pins
/// the night theme on its own padded night ground, so the sample reads as a
/// night surface in either catalog theme.
class _Sample extends StatelessWidget {
  const _Sample({this.night = false, required this.child});

  final bool night;
  final Widget child;

  @override
  Widget build(BuildContext context) => night
      ? CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchSurface(
            block: CatchSurfaceBlock.plain,
            padding: CatchSurfacePadding.sm,
            child: child,
          ),
        )
      : SizedBox(
          width: double.infinity,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: child,
          ),
        );
}
