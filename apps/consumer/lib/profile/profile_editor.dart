import 'dart:async';

import 'package:catch_consumer_app/profile/profile_edit_controller.dart';
import 'package:catch_consumer_app/profile/shared/photo_upload_controller.dart';
import 'package:catch_consumer_app/profile/shared/profile_photo_editor_screen.dart';
import 'package:catch_consumer_app/profile/widgets/inline_editor_save.dart';
import 'package:catch_consumer_app/profile/widgets/profile_tab_body.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The guest's own editable profile, wired to the profile edit and photo
/// upload controllers. [ProfileTabBody] draws it from values and callbacks.
class ProfileEditor extends ConsumerWidget {
  const ProfileEditor({
    super.key,
    required this.user,
    required this.uploadState,
    required this.builder,
  });

  final UserProfile user;
  final PhotoUploadState uploadState;
  final ProfileTabBodyBuilder builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProfileTabBody(
      user: user,
      uploadState: uploadState,
      builder: builder,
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
          ref: ref,
          index: request.index,
          photo: request.photo,
          canDelete: request.canDelete,
        ),
      ),
      onDeletePhoto: (intent) => unawaited(
        PhotoUploadController.uploadPhotoMutation.run(ref, (tx) async {
          await tx
              .get(photoUploadControllerProvider.notifier)
              .deletePhoto(intent.index);
        }),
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
