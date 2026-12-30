import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:flutter/foundation.dart';

/// A photo the host picked that the event does not have yet: before the
/// event exists it waits on the phone, and it is sent once there is an event.
@immutable
class CreatePickedPhoto {
  const CreatePickedPhoto({required this.id, required this.bytes});

  final String id;

  /// What its square shows until it is uploaded.
  final Uint8List bytes;
}

/// What a host can do with one of an event's photos.
enum EventPhotoAction {
  cover,
  earlier,
  later,
  remove;

  /// Whether the photo at [index] of [count] can do this: the first photo is
  /// the cover and has nowhere earlier to go, the last nowhere later.
  bool isPossible(int index, int count) => switch (this) {
    cover || earlier => index > 0,
    later => index < count - 1,
    remove => true,
  };
}

/// [photos] after [action] on the one at [url], numbered in their new order.
/// Null when the photo is no longer there or cannot do it.
List<UploadedPhoto>? eventPhotosAfter(
  List<UploadedPhoto> photos,
  String url,
  EventPhotoAction action,
) {
  final next = photosAfter(
    photos,
    photos.indexWhere((photo) => photo.url == url),
    action,
  );
  return next == null ? null : numberedEventPhotos(next);
}

/// [photos] after [action] on the one at [index], or null when there is no
/// such photo or it cannot do it.
List<T>? photosAfter<T>(List<T> photos, int index, EventPhotoAction action) {
  if (index < 0 || !action.isPossible(index, photos.length)) return null;
  final next = [...photos];
  final photo = next.removeAt(index);
  switch (action) {
    case EventPhotoAction.cover:
      next.insert(0, photo);
    case EventPhotoAction.earlier:
      next.insert(index - 1, photo);
    case EventPhotoAction.later:
      next.insert(index + 1, photo);
    case EventPhotoAction.remove:
      break;
  }
  return next;
}

/// [photos] with each one's position its place in the list.
List<UploadedPhoto> numberedEventPhotos(List<UploadedPhoto> photos) => [
  for (final (index, photo) in photos.indexed) photo.copyWith(position: index),
];
