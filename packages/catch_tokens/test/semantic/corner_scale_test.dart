import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Corners that are not a step of the scale, with the reason.
const _ownCorners = {
  // The bite a ticket's tear line takes out of its edge, not a box's corner.
  'ticketNotchRadius',
  // Half a top bar control's height: a pill whatever the height is.
  'controlRadius',
  // The photo card of a person, until it is a tile (#3484).
  'personPolaroidRadius',
  'personPolaroidMediaRadius',
};

void main() {
  test('every named corner is a step of the corner scale', () {
    final radius = RegExp(
      r'static (?:const|final) double (\w*Radius)\s*=\s*([^;]+);',
    );
    final found = <String, String>{};
    for (final file in Directory(
      'lib/src',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final match in radius.allMatches(file.readAsStringSync())) {
        found[match[1]!] = match[2]!.trim();
      }
    }
    expect(found, isNotEmpty);
    expect(found.keys, containsAll(_ownCorners));

    final offScale = {
      for (final entry in found.entries)
        if (!_ownCorners.contains(entry.key) &&
            !entry.value.startsWith('CatchRadius.'))
          entry.key: entry.value,
    };
    expect(
      offScale,
      isEmpty,
      reason: 'Use a CatchRadius step (docs/ui_rules.md, R5).',
    );
  });
}
