import 'package:catch_consumer_app/profile/widgets/profile_inline_editors.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';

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
