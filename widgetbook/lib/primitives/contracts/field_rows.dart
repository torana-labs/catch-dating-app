import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';


@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchFieldSupportRow,
  path: '[Core primitives]/Inputs',
)
Widget catchFieldSupportRowContractStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookContractFrame(
    title: 'CatchFieldSupportRow',
    contractId: 'catch.field.support_row',
    states: const ['helper', 'counter', 'error'],
    children: [
      WidgetbookContractStateCard(
        label: 'helper',
        child: CatchFieldSupportRow(
          text: 'Shown on your public profile.',
          color: t.ink3,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'counter',
        child: CatchFieldSupportRow(
          text: 'Keep it concise.',
          counter: '19 / 300',
          color: t.ink3,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'error',
        child: CatchFieldSupportRow(
          text: 'Choose at least one option.',
          color: t.danger,
          showErrorIcon: true,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchStepperRepeatButton,
  path: '[Core primitives]/Inputs',
)
Widget catchFieldRepeatButtonContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchStepperRepeatButton',
    contractId: 'catch.number_stepper.repeat_button',
    states: const [
      'enabled',
      'disabled',
      'pressed',
      'repeating',
      'keyboard-focused',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'enabled / disabled / press / hold to repeat',
        child: WidgetbookContractWrap(
          children: [
            CatchStepperRepeatButton(
              icon: CatchIcons.remove,
              semanticLabel: 'Decrease',
              enabled: true,
              onStep: widgetbookNoop,
            ),
            CatchStepperRepeatButton(
              icon: CatchIcons.add,
              semanticLabel: 'Increase',
              enabled: true,
              onStep: widgetbookNoop,
            ),
            CatchStepperRepeatButton(
              icon: CatchIcons.add,
              semanticLabel: 'Increase disabled',
              enabled: false,
              onStep: widgetbookNoop,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'keyboard-focused · use Tab',
        child: CatchStepperRepeatButton(
          icon: CatchIcons.add,
          semanticLabel: 'Increase from keyboard',
          enabled: true,
          onStep: widgetbookNoop,
        ),
      ),
    ],
  );
}
