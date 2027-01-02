import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the profile record takes every choice its editor offers', () {
    for (final (values, taken) in <(List<Enum>, List<String>?)>[
      (
        EducationLevel.values,
        CatchContractConstraints.updateUserProfilePatchEducation.enumValues,
      ),
      (
        Religion.values,
        CatchContractConstraints.updateUserProfilePatchReligion.enumValues,
      ),
      (
        Language.values,
        CatchContractConstraints.updateUserProfilePatchLanguages.itemEnumValues,
      ),
      (
        RelationshipGoal.values,
        CatchContractConstraints
            .updateUserProfilePatchRelationshipGoal
            .enumValues,
      ),
      (
        DrinkingHabit.values,
        CatchContractConstraints.updateUserProfilePatchDrinking.enumValues,
      ),
      (
        SmokingHabit.values,
        CatchContractConstraints.updateUserProfilePatchSmoking.enumValues,
      ),
      (
        WorkoutFrequency.values,
        CatchContractConstraints.updateUserProfilePatchWorkout.enumValues,
      ),
      (
        DietaryPreference.values,
        CatchContractConstraints.updateUserProfilePatchDiet.enumValues,
      ),
      (
        ChildrenStatus.values,
        CatchContractConstraints.updateUserProfilePatchChildren.enumValues,
      ),
    ]) {
      expect(
        [for (final value in values) value.name],
        unorderedEquals(taken!),
        reason: '${values.first.runtimeType}',
      );
    }

    const height = CatchContractConstraints.updateUserProfilePatchHeight;
    expect(minimumHeightCm, height.minimum);
    expect(maximumHeightCm, height.maximum);

    final market = RegExp(
      CatchContractConstraints.updateUserProfilePatchCity.pattern!,
    );
    for (final city in defaultCityOptions.where(
      (city) => city.profileSelectable,
    )) {
      expect(city.effectiveMarketId, matches(market));
    }
  });
}
