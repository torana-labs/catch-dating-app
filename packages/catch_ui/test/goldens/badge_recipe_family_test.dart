@Tags(['golden'])
library;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('passive badge recipes retain geometry at scale $scale', (
      tester,
    ) async {
      await matchCatchGolden(
        tester,
        'badge_recipe_family@$scale',
        textScale: scale,
        size: const Size(440, 1700),
        builder: (context) => Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 16,
            runSpacing: 24,
            children: [
              for (final (label, child) in <(String, Widget)>[
                ('metadata', const CatchBadge(label: 'Live music')),
                for (final tone in CatchBadgeTone.values)
                  (tone.name, CatchBadge(label: 'Small label', tone: tone)),
                for (final emphasis in [
                  CatchBadgeEmphasis.solid,
                  CatchBadgeEmphasis.outline,
                ])
                  (
                    emphasis.name,
                    CatchBadge(label: 'Members', emphasis: emphasis),
                  ),
                ('live', const CatchBadge.live(label: 'Live')),
                (
                  'privacy',
                  CatchBadge(label: 'Private', icon: CatchIcons.locked),
                ),
                ('optional', const CatchBadge.optional(label: 'Optional')),
                (
                  'optional error',
                  const CatchBadge.optional(label: 'Optional', hasError: true),
                ),
                for (final count in [0, 1, 99, 100])
                  (
                    'unread $count',
                    CatchCountBadge.label(
                      count: count,
                      semanticsLabel: '$count unread messages',
                    ),
                  ),
                (
                  'new match',
                  const CatchStatusIndicator(
                    size: CatchSpacing.s2,
                    semanticsLabel: 'New match',
                  ),
                ),
              ])
                SizedBox(
                  width: 192,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(fontSize: 11)),
                      const SizedBox(height: 8),
                      child,
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }, tags: const ['golden']);
  }
}
