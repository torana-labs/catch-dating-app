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
