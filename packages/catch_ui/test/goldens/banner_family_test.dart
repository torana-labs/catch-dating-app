@Tags(['golden'])
library;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('the lines in a top bar at scale $scale', (tester) async {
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
              action: CatchNoticeAction(label: 'Try again', onPressed: () {}),
            ),
            CatchBannerStatus(
              id: 'offline',
              label: 'Offline',
              message: 'Some of this may be out of date',
              icon: CatchIcons.offline,
            ),
          ],
        ),
      );
    }, tags: const ['golden']);
  }
}
