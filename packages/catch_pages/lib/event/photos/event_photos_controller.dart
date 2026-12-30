import 'dart:async';

import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_pages/event/photos/event_photos_state.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_photos_controller.g.dart';

/// One event's photos for whoever may see them, the same for the host team
/// and for guests: the shared album, picking several photos at once,
/// per-photo upload progress and retry, and showing, removing or reporting
/// one.
///
/// Uploads run one at a time so progress reads in order and a slow network
/// is not split across several files.
@riverpod
class EventPhotosController extends _$EventPhotosController {
  static final addPhotosMutation = Mutation<void>();
  static final reviewMutation = Mutation<void>();

  final _cancellationTokens = <String, ImageUploadCancellationToken>{};
  final _images = <String, XFile>{};
  Future<void> _queue = Future.value();

  @override
  Future<EventPhotosState> build(String eventId) async {
    ref.onDispose(() {
      for (final token in _cancellationTokens.values) {
        unawaited(token.cancel());
      }
    });
    final album = await ref.watch(eventHostPhotoAlbumProvider(eventId).future);
    return EventPhotosState(album: album);
  }

  /// Picks up to the remaining number of photos and shares each in turn.
  Future<void> addPhotos() async {
    final current = state.value;
    if (current == null || !current.canAdd) return;
    final picked = await ref
        .read(imageUploadRepositoryProvider)
        .pickImages(
          purpose: ImageUploadPurpose.eventHostPhoto,
          limit: current.remainingSlots,
        );
    if (!ref.mounted || picked.isEmpty) return;
    final latest = state.value ?? current;
    final uploads = <EventPhotoUpload>[];
    for (final image in picked.take(latest.remainingSlots)) {
      final photoId = ImageUploadRepository.createMediaId();
      _images[photoId] = image;
      uploads.add(EventPhotoUpload(photoId: photoId));
    }
    state = AsyncData(
      latest.copyWith(uploads: [...latest.uploads, ...uploads]),
    );
    for (final upload in uploads) {
      _enqueue(upload.photoId);
    }
    await _queue;
  }

  /// Uploads a failed photo again under the same photo id.
  Future<void> retry(String photoId) {
    final upload = _upload(photoId);
    if (upload == null || !upload.canRetry) return Future.value();
    _replace(
      upload.copyWith(stage: EventPhotoUploadStage.preparing, progress: 0),
    );
    _enqueue(photoId);
    return _queue;
  }

  /// Forgets a failed upload.
  void dismiss(String photoId) {
    final current = state.value;
    if (current == null) return;
    unawaited(_cancellationTokens.remove(photoId)?.cancel());
    _images.remove(photoId);
    state = AsyncData(
      current.copyWith(
        uploads: [
          for (final upload in current.uploads)
            if (upload.photoId != photoId) upload,
        ],
      ),
    );
  }

  /// Loads the album again once its image links have run out, keeping the
  /// uploads on their way.
  Future<void> refreshExpired() async {
    final expiresAt = state.value?.album.urlsExpireAt;
    if (expiresAt == null || DateTime.now().isBefore(expiresAt)) return;
    final album = await ref
        .read(eventHostPhotosRepositoryProvider)
        .listPhotos(eventId);
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData(current.copyWith(album: album));
  }

  /// Removes a shared photo; nobody sees it any longer.
  Future<void> remove(String photoId) async {
    await ref
        .read(eventHostPhotosRepositoryProvider)
        .deletePhoto(eventId: eventId, photoId: photoId);
    _dropPhoto(photoId);
  }

  /// Shows guests a held photo.
  Future<void> show(String photoId) async {
    final shown = await ref
        .read(eventHostPhotosRepositoryProvider)
        .showPhoto(eventId: eventId, photoId: photoId);
    _replacePhoto(shown);
  }

  /// Reports a photo; answers whether it is hidden until the host looks.
  Future<bool> report(String photoId, String reasonCode) async {
    final hidden = await ref
        .read(eventHostPhotosRepositoryProvider)
        .reportPhoto(
          eventId: eventId,
          photoId: photoId,
          reasonCode: reasonCode,
        );
    if (!ref.mounted || !hidden) return hidden;
    if (state.value?.album.canManage ?? false) {
      ref.invalidateSelf();
    } else {
      _dropPhoto(photoId);
    }
    return hidden;
  }

  void _dropPhoto(String photoId) => _changePhotos(
    (photos) => [
      for (final photo in photos)
        if (photo.photoId != photoId) photo,
    ],
  );

  void _replacePhoto(EventHostPhoto next) => _changePhotos(
    (photos) => [
      for (final photo in photos) photo.photoId == next.photoId ? next : photo,
    ],
  );

  void _changePhotos(
    List<EventHostPhoto> Function(List<EventHostPhoto>) change,
  ) {
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData(
      current.copyWith(
        album: current.album.copyWith(photos: change(current.photos)),
      ),
    );
  }

  void _enqueue(String photoId) {
    _queue = _queue.then((_) => _share(photoId));
  }

  Future<void> _share(String photoId) async {
    if (!ref.mounted) return;
    final upload = _upload(photoId);
    final image = _images[photoId];
    if (upload == null || upload.isFailed || image == null) return;
    final token = ImageUploadCancellationToken();
    _cancellationTokens[photoId] = token;
    try {
      final uid = requireSignedInUid(ref, action: 'share event photos');
      final photo = await ref
          .read(eventHostPhotosRepositoryProvider)
          .addPhoto(
            eventId: eventId,
            photoId: photoId,
            uploaderUid: uid,
            image: image,
            asGuest: !(state.value?.album.canManage ?? false),
            cancellationToken: token,
            onProgress: (progress) => _onProgress(photoId, progress),
          );
      if (!ref.mounted) return;
      _images.remove(photoId);
      _land(photo);
    } on Object catch (error) {
      if (!ref.mounted || token.isCancellationRequested) return;
      final latest = _upload(photoId);
      if (latest != null) {
        _replace(
          latest.copyWith(
            stage: isEventPhotoRefused(error)
                ? EventPhotoUploadStage.refused
                : EventPhotoUploadStage.failed,
            error: error,
          ),
        );
      }
    } finally {
      if (identical(_cancellationTokens[photoId], token)) {
        _cancellationTokens.remove(photoId);
      }
    }
  }

  void _onProgress(String photoId, ImageUploadProgress progress) {
    if (!ref.mounted) return;
    final upload = _upload(photoId);
    if (upload == null) return;
    _replace(
      upload.copyWith(
        stage: switch (progress.stage) {
          ImageUploadJobStage.uploading => EventPhotoUploadStage.uploading,
          ImageUploadJobStage.attaching ||
          ImageUploadJobStage.complete => EventPhotoUploadStage.sharing,
          _ => EventPhotoUploadStage.preparing,
        },
        progress: progress.fraction,
      ),
    );
  }

  void _land(EventHostPhoto photo) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        album: current.album.copyWith(
          photos: [
            photo,
            for (final existing in current.photos)
              if (existing.photoId != photo.photoId) existing,
          ],
        ),
        uploads: [
          for (final upload in current.uploads)
            if (upload.photoId != photo.photoId) upload,
        ],
      ),
    );
  }

  EventPhotoUpload? _upload(String photoId) {
    for (final upload in state.value?.uploads ?? const <EventPhotoUpload>[]) {
      if (upload.photoId == photoId) return upload;
    }
    return null;
  }

  void _replace(EventPhotoUpload next) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        uploads: [
          for (final upload in current.uploads)
            upload.photoId == next.photoId ? next : upload,
        ],
      ),
    );
  }
}
