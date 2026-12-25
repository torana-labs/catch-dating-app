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
        size: const Size(400, 1100),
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
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CatchMetaRow.entry(
                    entry: CatchMetaEntry(label: 'Tonight'),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CatchMetaRow.entry(
                    entry: CatchMetaEntry(
                      label: 'Bandra West',
                      icon: CatchIcons.location,
                      iconColor: t.primary,
                      color: t.ink,
                    ),
                    isStrong: true,
                  ),
                ),
                CatchMetaRow.flow(
                  entries: [
                    CatchMetaEntry(
                      label: 'Friday evening',
                      icon: CatchIcons.event,
                    ),
                    CatchMetaEntry(label: 'Bandra West'),
                    CatchMetaEntry(label: 'Easy pace'),
                  ],
                ),
                CatchMetaRow.flow(
                  maxLines: 2,
                  entries: [
                    CatchMetaEntry(
                      label: 'Friday evening',
                      icon: CatchIcons.event,
                    ),
                    CatchMetaEntry(label: 'A longer location label'),
                  ],
                ),
                CatchMetaRow.group(
                  entries: [
                    CatchMetaEntry(label: 'Tonight', icon: CatchIcons.event),
                    CatchMetaEntry(label: 'Bandra West'),
                  ],
                  trailing: CatchMetaEntry(label: '2.4 km'),
                ),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: CatchMetaRow.group(
                    entries: [
                      CatchMetaEntry(label: 'Tonight', icon: CatchIcons.event),
                      CatchMetaEntry(label: 'Bandra West'),
                    ],
                    trailing: CatchMetaEntry(label: '2.4 km'),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }, tags: const ['golden']);
  }
}
