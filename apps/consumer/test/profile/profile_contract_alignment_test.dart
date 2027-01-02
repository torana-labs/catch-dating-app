import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the profile record takes every choice its editor offers', () {
    final state = SelfProfileEditTabState.fromProfile(
      l10n: AppLocalizationsEn(),
      user: buildUser(uid: 'profile-contract-user'),
      today: DateTime(2026, 7, 18),
      uploadState: const PhotoUploadState(),
    );
    final rows = {
      for (final row in [...state.aboutSectionRows, ...state.lifestyleRows])
        row.id: row,
    };
    List<Object?> offered(String id) => switch (rows[id]) {
      CatchFormSingleChoiceRow<Object?, Object?>(:final values) => values,
      CatchFormMultiChoiceRow<Object?, Object?>(:final values) => values,
      final other => throw StateError('$id offers no choices: $other'),
    };

    for (final (id, taken) in [
      (
        'education',
        CatchContractConstraints.updateUserProfilePatchEducation.enumValues,
      ),
      (
        'religion',
        CatchContractConstraints.updateUserProfilePatchReligion.enumValues,
      ),
      (
        'languages',
        CatchContractConstraints.updateUserProfilePatchLanguages.itemEnumValues,
      ),
      (
        'relationshipGoal',
        CatchContractConstraints
            .updateUserProfilePatchRelationshipGoal
            .enumValues,
      ),
      (
        'drinking',
        CatchContractConstraints.updateUserProfilePatchDrinking.enumValues,
      ),
      (
        'smoking',
        CatchContractConstraints.updateUserProfilePatchSmoking.enumValues,
      ),
      (
        'workout',
        CatchContractConstraints.updateUserProfilePatchWorkout.enumValues,
      ),
      ('diet', CatchContractConstraints.updateUserProfilePatchDiet.enumValues),
      (
        'children',
        CatchContractConstraints.updateUserProfilePatchChildren.enumValues,
      ),
    ]) {
      expect(
        [for (final value in offered(id).cast<Enum>()) value.name],
        unorderedEquals(taken!),
        reason: id,
      );
    }

    const height = CatchContractConstraints.updateUserProfilePatchHeight;
    final heights = offered('height').cast<int>();
    expect(heights.reduce((a, b) => a < b ? a : b), height.minimum);
    expect(heights.reduce((a, b) => a > b ? a : b), height.maximum);

    final market = RegExp(
      CatchContractConstraints.updateUserProfilePatchCity.pattern!,
    );
    for (final city in offered('city').cast<CityOption>()) {
      expect(city.effectiveMarketId, matches(market));
    }
  });
}
