import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _counts([Object? foodNeeds]) => {
  'programId': 'program-1',
  'serverTimeMillis': 1800000000000,
  'accessExpiresAtMillis': null,
  'guestCount': 2,
  'householdCount': 1,
  'functions': const <Object?>[],
  'hotels': const <Object?>[],
  'foodNeeds': ?foodNeeds,
};

void main() {
  test('reads how many guests have each food need, in the order sent', () {
    final counts = ProgramStakeholderCounts.fromCallableData(
      _counts([
        {'need': 'jain', 'guestCount': 64},
        {'need': 'somethingNewer', 'guestCount': 2},
        {'need': 'nutAllergy', 'guestCount': 7},
      ]),
    );
    expect(counts.foodNeeds, const <ProgramFoodNeedCount>[
      (need: ProgramFoodNeed.jain, guests: 64),
      (need: ProgramFoodNeed.nutAllergy, guests: 7),
    ]);
  });

  test('a server that predates food needs reads as none shared', () {
    expect(
      ProgramStakeholderCounts.fromCallableData(_counts()).foodNeeds,
      isEmpty,
    );
  });
}
