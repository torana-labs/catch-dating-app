@Tags(['golden'])
library;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('the strips under a top bar at scale $scale', (tester) async {
      await matchCatchGolden(
        tester,
        'banner_family${scale == 1 ? '' : '@2.0'}',
        textScale: scale,
        size: const Size(440, 480),
        builder: (context) => CatchBanner.statuses(
          statuses: [
            CatchBannerStatus(
              id: 'practice',
              label: 'Practice',
              message: 'Sample guests only. Nothing here is sent.',
              icon: CatchIcons.people,
              color: CatchTokens.of(context).danger,
              actions: [
                CatchBannerAction(label: 'End', onPressed: () {}),
                CatchBannerAction(
                  label: 'More tools',
                  icon: CatchIcons.more,
                  onPressed: () {},
                ),
              ],
            ),
            CatchBannerStatus(
              id: 'offline',
              label: 'Offline',
              message: 'Changes save when you reconnect.',
              icon: CatchIcons.offline,
              color: CatchTokens.of(context).warning,
            ),
          ],
        ),
      );
    }, tags: const ['golden']);
  }
}
