@Tags(['golden'])
library;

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
              id: 'incomplete',
              label: 'Some of this didn’t load',
              message: 'Check your connection.',
              actions: [
                CatchNoticeAction(label: 'Try again', onPressed: () {}),
              ],
            ),
            CatchBannerStatus(
              id: 'offline',
              label: 'Offline',
              message: 'Changes save when you reconnect.',
              icon: CatchIcons.offline,
            ),
          ],
        ),
      );
    }, tags: const ['golden']);
  }
}
