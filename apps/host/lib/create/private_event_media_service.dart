import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'private_event_media_service.g.dart';

// The controller that uses this service retains it while photos upload.
@riverpod
PrivateEventMediaService privateEventMediaService(Ref ref) {
  return PrivateEventMediaService(
    images: ref.watch(imageUploadRepositoryProvider),
    currentUserId: () => ref.mounted ? ref.readSignedInUid() : null,
  );
}

/// Picks and uploads an event's photos, for the create flow and for editing.
/// It never deletes an upload: a photo the event did not take yet is kept for
/// a retry.
class PrivateEventMediaService {
  const PrivateEventMediaService({
    required this.images,
    required this.currentUserId,
  });
  final ImageUploadRepository images;
  final String? Function() currentUserId;

  void _requireActor(String userId) {
    if (currentUserId() != userId) {
      throw const SignInRequiredException('upload event photos');
    }
  }

  Future<List<XFile>> pick({required String userId}) {
    _requireActor(userId);
    return images.pickImages(
      purpose: ImageUploadPurpose.eventPhoto,
      imageQuality: 82,
    );
  }

  /// Uploads [photos] one after another. One that fails does not stop the
  /// rest; only signing out does.
  Future<EventPhotoUploads> upload({
    required String userId,
    required String eventId,
    required List<XFile> photos,
  }) async {
    final uploaded = <UploadedPhoto>[];
    final failed = <XFile>[];
    Object? error;
    for (final (index, photo) in photos.indexed) {
      _requireActor(userId);
      try {
        final upload = await images.uploadEventPhotoWithMetadata(
          eventId: eventId,
          position: index,
          image: photo,
        );
        uploaded.add(
          UploadedPhoto.fromUpload(
            url: upload.url,
            storagePath: upload.storagePath,
            position: index,
          ),
        );
      } on Object catch (cause) {
        failed.add(photo);
        error ??= cause;
      }
    }
    _requireActor(userId);
    return (uploaded: uploaded, failed: failed, error: error);
  }
}

/// What came of uploading some photos: the ones that made it, the ones to
/// try again, and why the first of those failed.
typedef EventPhotoUploads = ({
  List<UploadedPhoto> uploaded,
  List<XFile> failed,
  Object? error,
});

/// The photos a host picked that are not on the event yet: some still to
/// upload, some uploaded but not yet accepted by the event. A retry sends only
/// what is here, and never uploads a photo twice.
///
/// It lives in memory, so photos that failed are picked again after the app
/// restarts.
class EventPhotoQueue {
  List<XFile> _toUpload = const [];
  List<UploadedPhoto> _uploaded = const [];

  List<XFile> get toUpload => _toUpload;
  List<UploadedPhoto> get uploaded => _uploaded;
  int get length => _toUpload.length + _uploaded.length;
  bool get isEmpty => length == 0;

  void add(List<XFile> picked) => _toUpload = [..._toUpload, ...picked];

  /// Takes the result of uploading [toUpload].
  void settle(EventPhotoUploads result) {
    _toUpload = result.failed;
    _uploaded = [..._uploaded, ...result.uploaded];
  }

  /// Lets go of the uploaded photos the event now has.
  void onEvent(Iterable<UploadedPhoto> photos) {
    final urls = {for (final photo in photos) photo.url};
    _uploaded = [
      for (final photo in _uploaded)
        if (!urls.contains(photo.url)) photo,
    ];
  }

  void clear() {
    _toUpload = const [];
    _uploaded = const [];
  }
}

/// The files behind the photos picked before their event exists.
class PickedPhotoFiles {
  final _files = <String, XFile>{};
  int _held = 0;

  /// Keeps [image], and gives the photo the form shows for it.
  Future<CreatePickedPhoto> hold(XFile image) async {
    final bytes = await image.readAsBytes();
    final id = 'picked-${_held++}';
    _files[id] = image;
    return CreatePickedPhoto(id: id, bytes: bytes);
  }

  /// The files of [photos], in their order, which are then let go.
  List<XFile> take(List<CreatePickedPhoto> photos) {
    final files = [for (final photo in photos) ?_files[photo.id]];
    _files.clear();
    return files;
  }
}
