@Tags(['golden'])
library;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

CatchThemeMode _themeOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? CatchThemeMode.night
    : CatchThemeMode.day;

/// A small tile that shows where a child lands.
class _Cell extends StatelessWidget {
  const _Cell(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => CatchSurface(
    padding: CatchSurfacePadding.sm,
    child: CatchText(label, variant: CatchTextVariant.bodyMeta, maxLines: 1),
  );
}

/// A two-column row that stacks below medium, inside a root of [width].
void main() {
  testWidgets('gaps, equal shares and wrapping', (tester) async {
    await matchCatchGolden(
      tester,
      'stack_family',
      size: const Size(440, 1130),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CatchStack(
            gap: CatchStackGap.g16,
            children: [
              for (final gap in CatchStackGap.values)
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: gap,
                  align: CatchStackAlign.center,
                  children: [
                    SizedBox(
                      width: 72,
                      child: CatchText(
                        gap.name,
                        variant: CatchTextVariant.labelKicker,
                      ),
                    ),
                    const _Cell('a'),
                    const _Cell('b'),
                    const _Cell('c'),
                  ],
                ),
              const CatchStack(
                direction: CatchStackDirection.row,
                equal: true,
                gap: CatchStackGap.g8,
                children: [_Cell('equal'), _Cell('shares'), _Cell('of width')],
              ),
              const CatchStack(
                direction: CatchStackDirection.row,
                justify: CatchStackJustify.between,
                children: [_Cell('between'), _Cell('the ends')],
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                wrap: true,
                gap: CatchStackGap.g8,
                children: [
                  for (final word
                      in 'a row that wraps onto new runs with the '
                              'same gap between them'
                          .split(' '))
                    _Cell(word),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }, tags: const ['golden']);

  testWidgets('a rail keeps its width on either side', (tester) async {
    await matchCatchGolden(
      tester,
      'stack_family_rail',
      size: const Size(440, 140),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: CatchStack(
            children: [
              CatchStack.rail(
                side: CatchStackPlacement.start,
                children: [_Cell('rail'), _Cell('the page')],
              ),
              CatchStack.rail(children: [_Cell('the page'), _Cell('rail')]),
            ],
          ),
        ),
      ),
    );
  }, tags: const ['golden']);
}
