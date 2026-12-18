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
class _Collapsing extends StatelessWidget {
  const _Collapsing({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: CatchRoot(
      theme: _themeOf(context),
      child: Builder(
        builder: (context) => CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              '${width.toInt()} px · ${CatchRootScope.of(context).sizeClass.name}',
              variant: CatchTextVariant.bodyMeta,
            ),
            const CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              collapseBelow: CatchWindowSize.medium,
              gap: CatchStackGap.section,
              children: [_Cell('first'), _Cell('second')],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Every rail width on [side], in an expanded root, then the same row
/// collapsed in a compact one.
class _Rails extends StatelessWidget {
  const _Rails({required this.side});

  final CatchStackPlacement side;

  @override
  Widget build(BuildContext context) {
    Widget row(CatchStackSize width) => CatchStack(
      direction: CatchStackDirection.row,
      railWidth: width,
      railSide: side,
      collapseBelow: CatchWindowSize.expanded,
      gap: CatchStackGap.g16,
      children: side == CatchStackPlacement.start
          ? [_Cell('${width.name} rail'), const _Cell('the page')]
          : [const _Cell('the page'), _Cell('${width.name} rail')],
    );
    return CatchStack(
      gap: CatchStackGap.g12,
      children: [
        CatchText(
          'railSide ${side.name}',
          variant: CatchTextVariant.labelBadge,
        ),
        CatchRoot(
          theme: _themeOf(context),
          size: CatchWindowSize.expanded,
          child: CatchStack(
            children: [for (final width in CatchStackSize.values) row(width)],
          ),
        ),
        CatchRoot(
          theme: _themeOf(context),
          size: CatchWindowSize.compact,
          child: row(CatchStackSize.wide),
        ),
      ],
    );
  }
}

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
                        variant: CatchTextVariant.labelBadge,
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

  testWidgets('a row collapses below medium: at 599 and at 600 px', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'stack_family_collapse',
      size: const Size(640, 320),
      builder: (context) => const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 24,
          children: [_Collapsing(width: 599), _Collapsing(width: 600)],
        ),
      ),
    );
  }, tags: const ['golden']);
  testWidgets('a rail keeps its width on either side and collapses in order', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'stack_family_rail',
      size: const Size(960, 740),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: CatchStack(
            gap: CatchStackGap.g24,
            children: [
              _Rails(side: CatchStackPlacement.start),
              _Rails(side: CatchStackPlacement.end),
            ],
          ),
        ),
      ),
    );
  }, tags: const ['golden']);
}
