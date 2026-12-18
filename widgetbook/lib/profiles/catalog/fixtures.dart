import 'package:catch_consumer_app/profile/widgets/profile_inline_editors.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

final widgetbookProfileViewer = ProfileSurfaceFixtures.viewer;

final widgetbookProfileIncompleteViewer =
    ProfileSurfaceFixtures.incompleteViewer;

final widgetbookProfileTargetProfile =
    ProfileSurfaceFixtures.targetPublicProfile;

final widgetbookProfileOwnProfile = ProfileSurfaceFixtures.ownPublicProfile;

const widgetbookProfileIdlePhotoUploadState = PhotoUploadState();

/// Previews draw the editors without saving anywhere.
const widgetbookProfileFieldSaver = ProfileFieldSaver(
  saveFields: _previewSave,
  saveFieldsFromLatest: _previewLatestSave,
);

Future<void> _previewSave(UpdateUserProfilePatch patch) async {}

Future<void> _previewLatestSave(
  UpdateUserProfilePatch Function(UserProfile latest) buildPatch,
) async {}

class ProfileInlineRelationshipGoalChoiceEntryEditor extends StatelessWidget {
  const ProfileInlineRelationshipGoalChoiceEntryEditor({super.key});

  @override
  Widget build(BuildContext context) {
    return ProfileInlineSingleChoiceEntryEditor<RelationshipGoal>(
      icon: CatchIcons.like,
      label: 'Looking for',
      contract: CatchContractConstraints.updateUserProfilePatchRelationshipGoal,
      contractValue: (value) => value.name,
      values: RelationshipGoal.values,
      currentValue: RelationshipGoal.relationship,
      fieldName: 'relationshipGoal',
      isExpanded: true,
      onTap: () {},
      onSaved: () {},
      onCancel: () {},
      patchForValue: (value) => UpdateUserProfilePatch(relationshipGoal: value),
      saver: widgetbookProfileFieldSaver,
    );
  }
}

class ProfileInlineLanguageMultiChoiceEntryEditor extends StatelessWidget {
  const ProfileInlineLanguageMultiChoiceEntryEditor({super.key});

  @override
  Widget build(BuildContext context) {
    return ProfileInlineMultiChoiceEntryEditor<Language>(
      icon: CatchIcons.web,
      label: 'Languages',
      contract: CatchContractConstraints.updateUserProfilePatchLanguages,
      contractValue: (value) => value.name,
      values: Language.values,
      currentValues: const [Language.english, Language.hindi],
      fieldName: 'languages',
      isExpanded: true,
      onTap: () {},
      onSaved: () {},
      onCancel: () {},
      patchForValues: (values) => UpdateUserProfilePatch(languages: values),
      saver: widgetbookProfileFieldSaver,
    );
  }
}

String widgetbookProfilePaceLabel(double value) {
  final seconds = value.round();
  final minutes = seconds ~/ 60;
  final remainder = (seconds % 60).toString().padLeft(2, '0');
  return '$minutes:$remainder';
}
