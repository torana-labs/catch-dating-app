import 'dart:async';

import 'package:catch_consumer_app/profile/profile_edit_controller.dart';
import 'package:catch_consumer_app/profile/shared/photo_upload_controller.dart';
import 'package:catch_consumer_app/profile/shared/profile_photo_editor_screen.dart';
import 'package:catch_consumer_app/profile/widgets/profile_saved_field.dart';
import 'package:catch_consumer_app/profile/widgets/profile_tab_body.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The guest's own editable profile, wired to the profile edit and photo
/// upload controllers. [ProfileTabBody] draws it from values and callbacks.
class ProfileEditor extends ConsumerWidget {
  const ProfileEditor({
    super.key,
    required this.data,
    required this.uploadState,
  });

  final CatchData<UserProfile> data;
  final PhotoUploadState uploadState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProfileTabBody(
      data: data,
      uploadState: uploadState,
      saver: ProfileFieldSaver(
        saveFields: (patch) => ProfileEditController.saveFieldsMutation.run(
          ref,
          (tx) async =>
              tx.get(profileEditControllerProvider.notifier).saveFields(patch),
        ),
        saveFieldsFromLatest: (buildPatch) =>
            ProfileEditController.saveFieldsMutation.run(
              ref,
              (tx) async => tx
                  .get(profileEditControllerProvider.notifier)
                  .saveFieldsFromLatest(buildPatch),
            ),
      ),
      onEditPhoto: (request) => unawaited(
        openProfilePhotoEditor(
          context: context,
          index: request.index,
          photo: request.photo,
          canDelete: request.canDelete,
        ),
      ),
      onReorderPhoto: (intent) => unawaited(
        PhotoUploadController.uploadPhotoMutation.run(ref, (tx) async {
          await tx
              .get(photoUploadControllerProvider.notifier)
              .reorderPhoto(
                fromIndex: intent.fromIndex,
                toIndex: intent.toIndex,
              );
        }),
      ),
    );
  }
}
