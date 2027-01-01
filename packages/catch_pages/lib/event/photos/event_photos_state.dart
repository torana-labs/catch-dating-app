import 'package:catch_events/domain/event_host_photos.dart';
import 'package:flutter/foundation.dart';

/// Where one picked photo is on its way to everyone who came. A [refused]
/// one was turned down for what it shows, so sending it again can't work.
enum EventPhotoUploadStage { preparing, uploading, sharing, failed, refused }

/// One picked photo that is not shared yet. The picked file itself stays
/// with the controller.
///
/// [photoId] is fixed when the photo is picked, so a retry replays the same
/// staged upload and share instead of creating a second photo.
@immutable
class EventPhotoUpload {
  const EventPhotoUpload({
    required this.photoId,
    this.stage = EventPhotoUploadStage.preparing,
    this.progress = 0,
    this.error,
  });

  final String photoId;
  final EventPhotoUploadStage stage;

  /// Byte progress from 0 to 1 while [stage] is uploading.
  final double progress;
  final Object? error;

  bool get canRetry => stage == EventPhotoUploadStage.failed;
  bool get isFailed => canRetry || stage == EventPhotoUploadStage.refused;

  EventPhotoUpload copyWith({
    EventPhotoUploadStage? stage,
    double? progress,
    Object? error,
  }) => EventPhotoUpload(
    photoId: photoId,
    stage: stage ?? this.stage,
    progress: (progress ?? this.progress).clamp(0, 1).toDouble(),
    error: error,
  );
}

/// The event's shared photos plus the photos still uploading.
@immutable
class EventPhotosState {
  const EventPhotosState({required this.album, this.uploads = const []});

  final EventHostPhotoAlbum album;
  final List<EventPhotoUpload> uploads;

  List<EventHostPhoto> get photos => album.photos;

  /// Slots left once the uploads in flight land.
  int get remainingSlots {
    final pending = uploads.where((upload) => !upload.isFailed).length;
    return (album.remainingSlots - pending).clamp(0, album.maxPhotos).toInt();
  }

  bool get canAdd => album.open && remainingSlots > 0;
  bool get isFull => album.maxPhotos > 0 && album.remainingSlots == 0;

  /// Photos guests can't see until the host looks at them.
  int get waitingForHost =>
      album.canManage ? photos.where((photo) => photo.held).length : 0;

  EventPhotosState copyWith({
    EventHostPhotoAlbum? album,
    List<EventPhotoUpload>? uploads,
  }) => EventPhotosState(
    album: album ?? this.album,
    uploads: uploads ?? this.uploads,
  );
}
