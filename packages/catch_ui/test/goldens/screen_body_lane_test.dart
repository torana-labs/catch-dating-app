@Tags(['golden'])
library;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

CatchThemeMode _themeOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? CatchThemeMode.night
    : CatchThemeMode.day;

/// A screen body of two sections, with or without the reading lane.
class _Body extends StatelessWidget {
  const _Body({required this.lane});

  final CatchPageBodySize lane;

  @override
  Widget build(BuildContext context) => CatchRoot(
    theme: _themeOf(context),
    // The pane holds the page open to the window, as a screen does.
    child: CatchPane(
      child: CatchPageBody.screen(
        lane: lane,
        children: [
          CatchSection(
            title: lane == CatchPageBodySize.reading
                ? 'In the reading lane'
                : 'Full width',
            children: [
              CatchIndexRow(
                title: 'Your plans',
                subtitle: '2 coming up',
                onTap: () {},
                end: const CatchRowEnd.opens(),
              ),
              CatchIndexRow(
                title: 'Payments and refunds',
                subtitle: 'Last paid ₹998 on 27 Oct',
                onTap: () {},
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
          const CatchSurface(
            child: CatchText(
              'Gutters are 20 on phones, 32 on tablets and 48 on desktops.',
              variant: CatchTextVariant.bodySmall,
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  const sizes = {
    'compact': Size(375, 420),
    'medium': Size(768, 420),
    'expanded': Size(1440, 420),
  };

  for (final MapEntry(key: sizeClass, value: size) in sizes.entries) {
    testWidgets('the lane at $sizeClass width', (tester) async {
      await matchCatchGolden(
        tester,
        'screen_body_lane_$sizeClass',
        size: size,
        builder: (_) => const _Body(lane: CatchPageBodySize.reading),
      );
    });
  }

  testWidgets('without a lane the body fills the expanded gutters', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'screen_body_full_expanded',
      size: sizes['expanded']!,
      builder: (_) => const _Body(lane: CatchPageBodySize.full),
    );
  });
}
