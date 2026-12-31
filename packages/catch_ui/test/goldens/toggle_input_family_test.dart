@Tags(['golden'])
library;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

void main() {
  for (final (platform, name) in const [
    (TargetPlatform.android, 'toggle_input_family'),
    (TargetPlatform.iOS, 'toggle_input_family_ios'),
  ]) {
    testWidgets('the switch, off and on, on ${platform.name}', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        await matchCatchGolden(
          tester,
          name,
          size: const Size(440, 100),
          builder: (context) => Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              spacing: 24,
              children: [
                CatchToggleInput(value: false, onChanged: (_) {}),
                CatchToggleInput(value: true, onChanged: (_) {}),
                const CatchToggleInput(value: false, onChanged: null),
                const CatchToggleInput(value: true, onChanged: null),
              ],
            ),
          ),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }, tags: const ['golden']);
  }
}
