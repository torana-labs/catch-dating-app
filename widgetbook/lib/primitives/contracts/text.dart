import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchText,
  path: '[Core primitives]/Typography',
)
Widget catchTextContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchText',
    contractId: 'catch.text',
    states: const [
      'roles',
      'recolored',
      'aligned',
      'clamped',
      'numeric',
      'trailing-icon',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'roles',
        description: 'The 19 type roles, then the three responsive ones.',
        child: _Root(
          child: CatchStack(
            gap: CatchStackGap.g6,
            children: [
              for (final variant in CatchTextVariant.values)
                CatchText(variant.name, variant: variant, maxLines: 1),
            ],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'recolored',
        description: 'Tones; inherit takes the ground ink.',
        child: _Root(
          child: CatchStack(
            direction: CatchStackDirection.row,
            wrap: true,
            gap: CatchStackGap.g12,
            children: [
              for (final tone in CatchTextTone.values)
                CatchText(
                  tone.name,
                  variant: CatchTextVariant.titleRow,
                  tone: tone,
                ),
            ],
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'aligned',
        child: _Root(
          child: CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchText('Start'),
              CatchText('Centred', align: TextAlign.center),
              CatchText('End', align: TextAlign.end),
            ],
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'clamped',
        child: _Root(
          child: CatchText(
            'A long description of the evening wraps past the line limit '
            'and ends in an ellipsis instead of growing the block, however '
            'much more of it there is to read.',
            maxLines: 2,
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'numeric',
        child: _Root(
          child: CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchText('11:11 · 1,111', variant: CatchTextVariant.titleBar),
              CatchText(
                '11:11 · 1,111',
                variant: CatchTextVariant.titleBar,
                numeric: true,
              ),
            ],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'trailing-icon',
        description: 'Stays with the last word however the text wraps.',
        child: _Root(
          child: CatchText(
            'The Lantern Lane Supper and Board Games Society',
            variant: CatchTextVariant.pageTitle,
            trailing: CatchIcon(
              CatchIcons.verified,
              size: CatchIconSize.lg,
              label: 'Verified',
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Quiet register',
  type: CatchText,
  path: '[Core primitives]/Typography',
)
Widget catchTextQuietRegister(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchText · quiet register',
    contractId: 'catch.text',
    states: const ['roles', 'numeric'],
    children: [
      WidgetbookContractStateCard(
        label: 'roles',
        description:
            'Host: the display roles in the platform font at 600, 20, 28 '
            'and 38; every other role as in the app register.',
        child: _Root(
          register: CatchRegister.quiet,
          child: CatchStack(
            gap: CatchStackGap.g6,
            children: [
              for (final variant in CatchTextVariant.values)
                CatchText(variant.name, variant: variant, maxLines: 1),
            ],
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'numeric',
        description: 'Numbers at 28 and 38 take tabular figures.',
        child: _Root(
          register: CatchRegister.quiet,
          child: CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchText('1,204', variant: CatchTextVariant.displayTitle),
              CatchText('19 of 26 in', variant: CatchTextVariant.displayTitle),
              CatchText('Rotate in 9:40', variant: CatchTextVariant.displayLg),
            ],
          ),
        ),
      ),
    ],
  );
}

class _Root extends StatelessWidget {
  const _Root({this.register = CatchRegister.app, required this.child});

  final CatchRegister register;
  final Widget child;

  @override
  Widget build(BuildContext context) => CatchRoot(
    theme: CatchThemeMode.day,
    size: CatchWindowSize.compact,
    register: register,
    child: child,
  );
}
