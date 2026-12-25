import 'package:catch_platform/media/uploaded_photo.dart';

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
  final index = photos.indexWhere((photo) => photo.url == url);
  if (index == -1 || !action.isPossible(index, photos.length)) return null;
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
  return numberedEventPhotos(next);
}

/// [photos] with each one's position its place in the list.
List<UploadedPhoto> numberedEventPhotos(List<UploadedPhoto> photos) => [
  for (final (index, photo) in photos.indexed) photo.copyWith(position: index),
];
