import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchWordmark,
  path: '[Core primitives]/Typography',
)
Widget catchWordmarkContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchWordmark',
    contractId: 'catch.text.wordmark',
    states: ['plain', 'product-line', 'beside-text', 'squeezed', 'night'],
    children: [
      WidgetbookContractStateCard(
        label: 'plain',
        description: 'The drawn outline at the bar size and a display size.',
        child: _Root(
          child: CatchStack(
            gap: CatchStackGap.g12,
            children: [
              CatchWordmark(label: 'Lantern'),
              CatchWordmark(label: 'Lantern', fontSize: 48),
            ],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'product-line',
        description: 'A sub-brand follows in lowercase deep coral.',
        child: _Root(
          child: CatchWordmark(label: 'Lantern', subBrand: 'Host'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'beside-text',
        description: 'Its baseline is the baseline of a line of text.',
        child: _Root(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: CatchSpacing.s3,
            children: [
              Flexible(
                child: CatchWordmark(label: 'Lantern', subBrand: 'Host'),
              ),
              Flexible(
                child: CatchText('Events', variant: CatchTextVariant.titleBar),
              ),
            ],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'squeezed',
        description: 'A narrow space shrinks it rather than clip it.',
        child: _Root(
          child: SizedBox(
            width: WidgetbookPreviewLayout.compactItemWidth,
            child: CatchWordmark(label: 'Lantern', subBrand: 'Host'),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description: 'Night ink, and coral for the product line.',
        child: _Root(
          theme: CatchThemeMode.night,
          child: CatchWordmark(label: 'Lantern', subBrand: 'Host'),
        ),
      ),
    ],
  );
}

class _Root extends StatelessWidget {
  const _Root({required this.child, this.theme = CatchThemeMode.day});

  final Widget child;
  final CatchThemeMode theme;

  @override
  Widget build(BuildContext context) =>
      CatchRoot(theme: theme, size: CatchWindowSize.compact, child: child);
}
