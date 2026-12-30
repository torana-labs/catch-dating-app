import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:catch_profiles/profiles.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_host_photos_repository.g.dart';

/// Photos an event's host team, and its guests when the host lets them, share
/// with everyone who checked in.
///
/// Whoever adds one stages an original in private Storage, then
/// `addEventHostPhoto` re-encodes it without EXIF or location metadata.
/// Guests and hosts read photos only through short-lived signed URLs.
abstract interface class EventHostPhotosRepository {
  /// Includes held photos for the people who may see them: every one for the
  /// host team, and their own for a guest.
  Future<EventHostPhotoAlbum> listPhotos(String eventId);

  /// Stages [image] and shares it. [photoId] makes a retry replay safely. A
  /// photo from a guest ([asGuest]) is checked first, so it can come back
  /// held, or be refused ([isEventPhotoRefused]).
  Future<EventHostPhoto> addPhoto({
    required String eventId,
    required String photoId,
    required String uploaderUid,
    required XFile image,
    bool asGuest = false,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  });

  Future<void> deletePhoto({required String eventId, required String photoId});

  /// The host team shows a held photo to the event's guests.
  Future<EventHostPhoto> showPhoto({
    required String eventId,
    required String photoId,
  });

  /// Reports a photo; answers whether guests stopped seeing it.
  Future<bool> reportPhoto({
    required String eventId,
    required String photoId,
    required String reasonCode,
  });

  /// Whether the host can tell guests the photos are ready, and when they
  /// did. [send] tells everyone who came and hasn't heard.
  Future<EventPhotosReadyNotice> photosReady(
    String eventId, {
    required bool send,
  });
}

/// Whether [error] is the server turning a photo down for what it shows, so
/// sending the same one again can't work.
bool isEventPhotoRefused(Object? error) =>
    error != null &&
    backendCallableErrorDetails(
          error,
          code: 'failed-precondition',
        )?['reason'] ==
        'photo_refused';

class FirebaseEventHostPhotosRepository implements EventHostPhotosRepository {
  const FirebaseEventHostPhotosRepository(this._functions, this._uploads);

  final FirebaseFunctions _functions;
  final ImageUploadRepository _uploads;

  @override
  Future<EventHostPhotoAlbum> listPhotos(String eventId) => _call(
    name: 'listEventHostPhotos',
    payload: ListEventHostPhotosCallableRequest(
      eventId: eventId,
      includeHeld: true,
    ).toJson(),
    action: 'load event photos',
    parse: (data) => EventHostPhotoAlbum.fromMap(_requiredMap(data)),
  );

  @override
  Future<EventHostPhoto> addPhoto({
    required String eventId,
    required String photoId,
    required String uploaderUid,
    required XFile image,
    bool asGuest = false,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    await _uploads.stageEventHostPhoto(
      eventId: eventId,
      photoId: photoId,
      uploaderUid: uploaderUid,
      image: image,
      asGuest: asGuest,
      onProgress: onProgress,
      cancellationToken: cancellationToken,
    );
    return _call(
      name: 'addEventHostPhoto',
      payload: AddEventHostPhotoCallableRequest(
        eventId: eventId,
        photoId: photoId,
      ).toJson(),
      action: 'share event photo',
      parse: _photo,
    );
  }

  @override
  Future<void> deletePhoto({
    required String eventId,
    required String photoId,
  }) => _call(
    name: 'deleteEventHostPhoto',
    payload: DeleteEventHostPhotoCallableRequest(
      eventId: eventId,
      photoId: photoId,
    ).toJson(),
    action: 'remove event photo',
    parse: (_) {},
  );

  @override
  Future<EventHostPhoto> showPhoto({
    required String eventId,
    required String photoId,
  }) => _call(
    name: 'showEventHostPhoto',
    payload: ShowEventHostPhotoCallableRequest(
      eventId: eventId,
      photoId: photoId,
    ).toJson(),
    action: 'show event photo',
    parse: _photo,
  );

  @override
  Future<bool> reportPhoto({
    required String eventId,
    required String photoId,
    required String reasonCode,
  }) => _call(
    name: 'reportEventHostPhoto',
    payload: ReportEventHostPhotoCallableRequest(
      eventId: eventId,
      photoId: photoId,
      reasonCode: reasonCode,
    ).toJson(),
    action: 'report event photo',
    parse: (data) => _requiredMap(data)['hidden'] == true,
  );

  @override
  Future<EventPhotosReadyNotice> photosReady(
    String eventId, {
    required bool send,
  }) => _call(
    name: 'tellEventGuestsPhotosReady',
    payload: TellEventGuestsPhotosReadyCallableRequest(
      eventId: eventId,
      action: send ? 'send' : 'view',
    ).toJson(),
    action: 'tell guests the photos are ready',
    parse: (data) => EventPhotosReadyNotice.fromMap(_requiredMap(data)),
  );

  Future<T> _call<T>({
    required String name,
    required Map<String, Object?> payload,
    required String action,
    required T Function(Object?) parse,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return parse(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: name,
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

/// One stateless callable facade shared by the host and guest photo surfaces.
@riverpod
EventHostPhotosRepository eventHostPhotosRepository(Ref ref) =>
    FirebaseEventHostPhotosRepository(
      ref.watch(firebaseFunctionsProvider),
      ref.watch(imageUploadRepositoryProvider),
    );

/// The event's shared photos for the signed-in viewer.
@riverpod
Future<EventHostPhotoAlbum> eventHostPhotoAlbum(Ref ref, String eventId) =>
    ref.watch(eventHostPhotosRepositoryProvider).listPhotos(eventId);

EventHostPhoto _photo(Object? data) =>
    EventHostPhoto.fromMap(_requiredMap(_requiredMap(data)['photo']));

Map<Object?, Object?> _requiredMap(Object? value) {
  if (value is Map<Object?, Object?>) return value;
  throw const FormatException('Invalid host photo payload.');
}
