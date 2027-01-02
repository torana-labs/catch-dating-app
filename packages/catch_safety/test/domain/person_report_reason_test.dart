import 'dart:io';

import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:flutter_test/flutter_test.dart';

// The server owns the reasons and which of them are urgent. A code it doesn't
// know is stored as an ordinary report, however serious it is.
void main() {
  final policy = File(
    '../../functions/src/domain/safety/safetyPolicy.ts',
  ).readAsStringSync();
  final list = policy.substring(
    policy.indexOf('DEFAULT_SAFETY_REASONS: SafetyReason[] = ['),
  );
  final server = {
    for (final match in RegExp(
      r'reason\(\s*"(\w+)",\s*"[^"]*",\s*(true|false)',
    ).allMatches(list.substring(0, list.indexOf('];'))))
      match[1]!: match[2] == 'true',
  };

  test('every reason on offer is one the server knows', () {
    expect(server, isNotEmpty);
    expect(
      server.keys,
      containsAll([
        for (final reason in PersonReportReason.values) reason.code,
      ]),
    );
  });

  test('every urgent reason is on offer, in the first group', () {
    expect(
      {
        for (final reason in PersonReportReason.values)
          if (reason.threatensSafety) reason.code,
      },
      {
        for (final MapEntry(key: code, value: severe) in server.entries)
          if (severe) code,
      },
    );
  });
}
