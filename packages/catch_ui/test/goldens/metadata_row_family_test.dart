@Tags(['golden'])
library;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('metadata row recipes at scale $scale', (tester) async {
      await matchCatchGolden(
        tester,
        'metadata_row_family@$scale',
        textScale: scale,
        size: const Size(400, 160),
        builder: (context) {
          final t = CatchTokens.of(context);
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 24,
              children: [
                CatchMetaRow(icon: CatchIcons.location, label: 'Bandra West'),
                CatchMetaRow(
                  icon: CatchIcons.event,
                  label: 'Friday evening',
                  color: t.ink2,
                  labelColor: t.primary,
                ),
              ],
            ),
          );
        },
      );
    }, tags: const ['golden']);
  }
}
