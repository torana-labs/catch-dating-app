import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';

/// Photos uploading at [indices], with [error] from an earlier upload.
PhotoUploadState photosUploadingAt(Set<int> indices, {Object? error}) =>
    PhotoUploadState(
      jobs: {
        for (final index in indices)
          index: const ImageUploadJobState(
            stage: ImageUploadJobStage.uploading,
          ),
      },
      uploadError: error,
    );
