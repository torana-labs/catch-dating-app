import 'package:catch_formats/formats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each way to run saves only its own numbers', () {
    const choice = EventProgression(kind: EventProgressionKind.pools);
    expect(choice.toJson().keys, [
      'kind',
      'poolSize',
      'matchMinutes',
      'changeoverMinutes',
    ]);
    expect(choice.copyWith(kind: EventProgressionKind.turns).toJson(), {
      'kind': 'turns',
      'turnMinutes': 5,
      'changeoverMinutes': 2,
    });
    expect(choice.copyWith(kind: EventProgressionKind.continuous).toJson(), {
      'kind': 'continuous',
    });
    for (final kind in EventProgressionKind.values) {
      final progression = EventProgression(kind: kind, changeoverMinutes: 0);
      expect(
        EventProgression.fromJson(progression.toJson()).toJson(),
        progression.toJson(),
      );
    }
    expect(
      EventProgression.fromJson(const {'kind': 'ladder'}).kind,
      EventProgressionKind.continuous,
    );
  });
}
