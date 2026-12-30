import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

const _photo = {
  'photoId': 'hostPhoto0000000001',
  'thumbnailUrl': 'https://signed.test/thumbnail.jpg',
  'displayUrl': 'https://signed.test/display.jpg',
  'width': 2048,
  'height': 1536,
  'uploadedByUid': 'host-1',
  'createdAtMillis': 1800000000000,
};

void main() {
  test('lists the album with access, organizer and signed photos', () async {
    final functions = _Functions()
      ..responses['listEventHostPhotos'] = {
        'eventId': 'event-1',
        'organizerName': 'Saturday Supper Club',
        'access': 'guest',
        'maxPhotos': 20,
        'canAdd': true,
        'guestPhotos': true,
        'photos': [
          {..._photo, 'addedBy': 'guest', 'mine': true, 'status': 'held'},
          {..._photo, 'photoId': 'hostPhoto0000000002', 'addedBy': 'host'},
        ],
        'urlsExpireAtMillis': 1800000900000,
      };
    final repository = FirebaseEventHostPhotosRepository(functions, _Uploads());

    final album = await repository.listPhotos('event-1');

    expect(functions.payloads['listEventHostPhotos'], {
      'eventId': 'event-1',
      'includeHeld': true,
    });
    expect(album.access, EventHostPhotoAccess.guest);
    expect(album.canManage, isFalse);
    expect(album.organizerName, 'Saturday Supper Club');
    expect(album.open, isTrue);
    expect(album.guestPhotos, isTrue);
    final [mine, hosts] = album.photos;
    expect(mine.displayUrl, 'https://signed.test/display.jpg');
    expect(mine.aspectRatio, closeTo(4 / 3, 0.001));
    expect((mine.mine, mine.held, mine.fromGuest), (true, true, true));
    expect((hosts.mine, hosts.held, hosts.fromGuest), (false, false, false));
    // Only the guest's own photos count against what they can add.
    expect(album.remainingSlots, 19);
  });

  test('an outsider album is empty and cannot be managed', () {
    final album = EventHostPhotoAlbum.fromMap(const {
      'eventId': 'event-1',
      'organizerName': null,
      'access': 'none',
      'maxPhotos': 100,
      'photos': <Object?>[],
      'urlsExpireAtMillis': 1800000900000,
    });
    expect(album.photos, isEmpty);
    expect(album.canManage, isFalse);
    expect(album.organizerName, isNull);
  });

  test('rejects a malformed album payload', () {
    final unsignedPhoto = Map<Object?, Object?>.of(_photo)..['displayUrl'] = '';
    final payload = <Object?, Object?>{
      'eventId': 'event-1',
      'access': 'host',
      'maxPhotos': 100,
      'photos': [unsignedPhoto],
      'urlsExpireAtMillis': 1,
    };
    expect(() => EventHostPhotoAlbum.fromMap(payload), throwsFormatException);
  });

  test('stages the original before sharing it under the same id', () async {
    final functions = _Functions()
      ..responses['addEventHostPhoto'] = {
        'eventId': 'event-1',
        'photo': _photo,
        'urlsExpireAtMillis': 1800000900000,
      };
    final uploads = _Uploads();
    final repository = FirebaseEventHostPhotosRepository(functions, uploads);
    final progress = <ImageUploadProgress>[];

    final photo = await repository.addPhoto(
      eventId: 'event-1',
      photoId: 'hostPhoto0000000001',
      uploaderUid: 'host-1',
      image: XFile.fromData(Uint8List(3), name: 'photo.jpg'),
      asGuest: true,
      onProgress: progress.add,
    );

    expect(uploads.staged, ['event-1/hostPhoto0000000001/host-1']);
    expect(uploads.guests, [true]);
    expect(progress.single.stage, ImageUploadJobStage.uploading);
    expect(functions.calls, ['addEventHostPhoto']);
    expect(functions.payloads['addEventHostPhoto'], {
      'eventId': 'event-1',
      'photoId': 'hostPhoto0000000001',
    });
    expect(photo.photoId, 'hostPhoto0000000001');
  });

  test('a failed staging upload never calls the add callable', () async {
    final functions = _Functions();
    final uploads = _Uploads()..failure = StateError('offline');
    final repository = FirebaseEventHostPhotosRepository(functions, uploads);

    await expectLater(
      repository.addPhoto(
        eventId: 'event-1',
        photoId: 'hostPhoto0000000001',
        uploaderUid: 'host-1',
        image: XFile.fromData(Uint8List(3), name: 'photo.jpg'),
      ),
      throwsStateError,
    );
    expect(functions.calls, isEmpty);
  });

  test('removes a photo by event and id', () async {
    final functions = _Functions()
      ..responses['deleteEventHostPhoto'] = {
        'eventId': 'event-1',
        'photoId': 'hostPhoto0000000001',
        'deleted': true,
      };
    final repository = FirebaseEventHostPhotosRepository(functions, _Uploads());

    await repository.deletePhoto(
      eventId: 'event-1',
      photoId: 'hostPhoto0000000001',
    );

    expect(functions.payloads['deleteEventHostPhoto'], {
      'eventId': 'event-1',
      'photoId': 'hostPhoto0000000001',
    });
  });

  test('shows and reports a photo by event and id', () async {
    final functions = _Functions()
      ..responses['showEventHostPhoto'] = {
        'eventId': 'event-1',
        'photo': {..._photo, 'addedBy': 'guest', 'status': 'shown'},
        'urlsExpireAtMillis': 1800000900000,
      }
      ..responses['reportEventHostPhoto'] = {
        'eventId': 'event-1',
        'photoId': 'hostPhoto0000000001',
        'hidden': true,
      };
    final repository = FirebaseEventHostPhotosRepository(functions, _Uploads());

    final shown = await repository.showPhoto(
      eventId: 'event-1',
      photoId: 'hostPhoto0000000001',
    );
    expect(shown.held, isFalse);
    expect(shown.fromGuest, isTrue);

    final hidden = await repository.reportPhoto(
      eventId: 'event-1',
      photoId: 'hostPhoto0000000001',
      reasonCode: 'privacy',
    );
    expect(hidden, isTrue);
    expect(functions.payloads['reportEventHostPhoto'], {
      'eventId': 'event-1',
      'photoId': 'hostPhoto0000000001',
      'reasonCode': 'privacy',
    });
  });

  test('asks before telling guests, and says who was told', () async {
    final functions = _Functions()
      ..responses['tellEventGuestsPhotosReady'] = {
        'eventId': 'event-1',
        'available': true,
        'newlyTold': 0,
        'toldAtMillis': null,
      };
    final repository = FirebaseEventHostPhotosRepository(functions, _Uploads());

    final before = await repository.photosReady('event-1', send: false);
    expect((before.available, before.toldAt), (true, null));
    expect(functions.payloads['tellEventGuestsPhotosReady'], {
      'eventId': 'event-1',
      'action': 'view',
    });

    functions.responses['tellEventGuestsPhotosReady'] = {
      'eventId': 'event-1',
      'available': true,
      'newlyTold': 12,
      'toldAtMillis': 1800000000000,
    };
    final after = await repository.photosReady('event-1', send: true);
    expect(after.newlyTold, 12);
    expect(after.toldAt, isNotNull);
    expect(functions.payloads['tellEventGuestsPhotosReady'], {
      'eventId': 'event-1',
      'action': 'send',
    });
  });
}

class _Uploads extends Fake implements ImageUploadRepository {
  final staged = <String>[];
  final guests = <bool>[];
  Object? failure;

  @override
  Future<String> stageEventHostPhoto({
    required String eventId,
    required String photoId,
    required String uploaderUid,
    required XFile image,
    bool asGuest = false,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    if (failure case final error?) throw error;
    staged.add('$eventId/$photoId/$uploaderUid');
    guests.add(asGuest);
    onProgress?.call(
      const ImageUploadProgress(
        stage: ImageUploadJobStage.uploading,
        fraction: 1,
      ),
    );
    return 'events/$eventId/hostPhotoUploads/$photoId/original.jpg';
  }
}

class _Functions extends Fake implements FirebaseFunctions {
  final responses = <String, Object?>{};
  final payloads = <String, Object?>{};
  final calls = <String>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    calls.add(name);
    return _Callable((value) {
      payloads[name] = value;
      return responses[name];
    });
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.respond);
  final Object? Function(Object?) respond;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result(respond(parameters) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
