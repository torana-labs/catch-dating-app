import 'package:catch_dating_app/contexts/profiles/domain/photo_upload_state.dart';
import 'package:catch_dating_app/user_profile/presentation/self_profile_edit_tab_state.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// The guest profile's form descriptors bind generated contract constraints.
// The Host forms and the gate's own probes live in
// apps/host/test/organizer/contract_alignment_test.dart.
void main() {
  final l10n = AppLocalizationsEn();

  setUp(() => AppConfig.configureEntrypointRole(AppRole.consumer));
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  test('consumer profile descriptors stay aligned with patch contracts', () {
    final state = SelfProfileEditTabState.fromProfile(
      l10n: l10n,
      user: buildUser(uid: 'profile-contract-user'),
      today: DateTime(2026, 7, 18),
      uploadState: const PhotoUploadState(),
    );

    expect(
      _alignmentIssues(state.aboutSectionRows, const {
        'displayName': 'updateUserProfilePatch.displayName',
        'email': 'updateUserProfilePatch.email',
        'instagramHandle': 'updateUserProfilePatch.instagramHandle',
        'height': 'updateUserProfilePatch.height',
        'city': 'updateUserProfilePatch.city',
        'occupation': 'updateUserProfilePatch.occupation',
        'company': 'updateUserProfilePatch.company',
        'education': 'updateUserProfilePatch.education',
        'religion': 'updateUserProfilePatch.religion',
        'relationshipGoal': 'updateUserProfilePatch.relationshipGoal',
      }),
      isEmpty,
    );
  });
}

List<String> _alignmentIssues<P>(
  Iterable<CatchFormRowDescriptor<P>> rows,
  Map<String, String> expectedContracts,
) {
  final issues = <String>[];
  final rowsById = {for (final row in rows) row.id: row};
  for (final entry in expectedContracts.entries) {
    final row = rowsById[entry.key];
    if (row == null) {
      issues.add('${entry.key}: descriptor missing');
      continue;
    }
    final contract = _contractFor(row);
    if (contract == null) {
      issues.add('${entry.key}: contract missing');
      continue;
    }
    if (contract.path != entry.value) {
      issues.add(
        '${entry.key}: expected ${entry.value}, found ${contract.path}',
      );
    }
    if (row case CatchFormTextRow<P>(
      maxLength: final explicitMax?,
    ) when contract.maxLength != null && explicitMax > contract.maxLength!) {
      issues.add(
        '${entry.key}: explicit maxLength $explicitMax exceeds contract '
        'maxLength ${contract.maxLength}',
      );
    }
  }
  return issues;
}

CatchContractFieldConstraints? _contractFor<P>(CatchFormRowDescriptor<P> row) {
  if (row is CatchFormTextRow<P>) return row.contract;
  if (row is CatchFormSingleChoiceRow<P, Object?>) return row.contract;
  if (row is CatchFormMultiChoiceRow<P, Object?>) return row.contract;
  if (row is CatchFormRangeRow<P>) return row.contract;
  if (row is CatchFormCustomRow<P>) return row.contract;
  return null;
}
