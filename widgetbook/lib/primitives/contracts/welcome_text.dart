import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchWelcomeText,
  path: '[Product materials]/Onboarding',
)
Widget catchWelcomeTextContractStates(BuildContext context) {
  final t = CatchTokens.of(context);
  const width = WidgetbookPreviewLayout.onboardingWelcomeLineWidth;
  return WidgetbookContractFrame(
    title: 'CatchWelcomeText',
    contractId: 'catch.welcome_text',
    states: const ['lead', 'reel', 'landed', 'large-text'],
    children: [
      WidgetbookContractStateCard(
        label: 'lead',
        child: SizedBox(
          width: width,
          child: CatchWelcomeText(text: 'Get', color: t.ink),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'reel',
        child: SizedBox(
          width: width,
          child: CatchWelcomeText(
            text: 'cooking',
            color: t.primary,
            periodColor: t.primary,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'landed',
        child: SizedBox(
          width: width,
          child: CatchWelcomeText(
            text: 'out more',
            color: t.ink,
            periodColor: CatchWelcomeColors.wordmarkBlank,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'large-text',
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: width,
            child: CatchWelcomeText(
              text: 'stretching',
              color: t.primary,
              periodColor: t.primary,
            ),
          ),
        ),
      ),
    ],
  );
}
