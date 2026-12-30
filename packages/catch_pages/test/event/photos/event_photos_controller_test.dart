import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_pages/event/photos/event_photos_controller.dart';
import 'package:catch_pages/event/photos/event_photos_state.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

EventHostPhoto _photo(
  String id, {
  bool mine = false,
  bool held = false,
  bool fromGuest = false,
}) => EventHostPhoto(
  photoId: id,
  thumbnailUrl: 'https://signed.test/$id/thumbnail.jpg',
  displayUrl: 'https://signed.test/$id/display.jpg',
  width: 2048,
  height: 1536,
  uploadedByUid: 'host-1',
  createdAt: DateTime(2026, 11, 12),
  mine: mine,
  held: held,
  fromGuest: fromGuest,
);

EventHostPhotoAlbum _album({
  List<EventHostPhoto> photos = const [],
  EventHostPhotoAccess access = EventHostPhotoAccess.host,
  int maxPhotos = 100,
  bool open = true,
  DateTime? urlsExpireAt,
}) => EventHostPhotoAlbum(
  eventId: 'event-1',
  organizerName: 'Saturday Supper Club',
  access: access,
  maxPhotos: maxPhotos,
  photos: photos,
  urlsExpireAt: urlsExpireAt ?? DateTime(2100),
  open: open,
  guestPhotos: true,
);

class _Photos implements EventHostPhotosRepository {
  _Photos(this.album);

  EventHostPhotoAlbum album;
  int listed = 0;
  bool hidesReported = false;
  final added = <String>[];
  final asGuest = <bool>[];
  final shown = <String>[];
  final reported = <String>[];
  final removed = <String>[];
  final failures = <String, Object>{};
  final pending = <String, Completer<void>>{};

  @override
  Future<EventHostPhotoAlbum> listPhotos(String eventId) async {
    listed++;
    return album;
  }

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
    onProgress?.call(
      const ImageUploadProgress(
        stage: ImageUploadJobStage.uploading,
        fraction: 0.5,
      ),
    );
    await pending[image.name]?.future;
    if (failures.remove(image.name) case final error?) throw error;
    added.add('$uploaderUid:${image.name}');
    this.asGuest.add(asGuest);
    return _photo(photoId, mine: true, fromGuest: asGuest);
  }

  @override
  Future<void> deletePhoto({
    required String eventId,
    required String photoId,
  }) async => removed.add(photoId);

  @override
  Future<EventHostPhoto> showPhoto({
    required String eventId,
    required String photoId,
  }) async {
    shown.add(photoId);
    return _photo(photoId, fromGuest: true);
  }

  @override
  Future<bool> reportPhoto({
    required String eventId,
    required String photoId,
    required String reasonCode,
  }) async {
    reported.add('$photoId:$reasonCode');
    return hidesReported;
  }

  @override
  Future<EventPhotosReadyNotice> photosReady(
    String eventId, {
    required bool send,
  }) => throw UnimplementedError();
}

class _Uploads extends Fake implements ImageUploadRepository {
  _Uploads(this.picked);

  final List<XFile> picked;
  int? limit;
  ImageUploadPurpose? purpose;

  @override
  Future<List<XFile>> pickImages({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
    int? limit,
  }) async {
    this.purpose = purpose;
    this.limit = limit;
    return picked;
  }
}

XFile _file(String name) => XFile(name);

Future<ProviderContainer> _container(_Photos photos, _Uploads uploads) async {
  final container = ProviderContainer(
    overrides: [
      eventHostPhotosRepositoryProvider.overrideWithValue(photos),
      imageUploadRepositoryProvider.overrideWithValue(uploads),
      uidProvider.overrideWith((ref) => Stream.value('host-1')),
    ],
  );
  addTearDown(container.dispose);
  final uid = container.listen(uidProvider, (_, _) {}, fireImmediately: true);
  addTearDown(uid.close);
  final state = container.listen(
    eventPhotosControllerProvider('event-1'),
    (_, _) {},
    fireImmediately: true,
  );
  addTearDown(state.close);
  await container.read(eventPhotosControllerProvider('event-1').future);
  return container;
}

EventPhotosState _state(ProviderContainer container) =>
    container.read(eventPhotosControllerProvider('event-1')).requireValue;

void main() {
  test(
    'picks photos within the remaining slots and shares each in turn',
    () async {
      final photos = _Photos(_album(photos: [_photo('old')], maxPhotos: 3));
      final uploads = _Uploads([_file('a.jpg'), _file('b.jpg')]);
      final container = await _container(photos, uploads);

      await container
          .read(eventPhotosControllerProvider('event-1').notifier)
          .addPhotos();

      expect(uploads.purpose, ImageUploadPurpose.eventHostPhoto);
      expect(uploads.limit, 2);
      expect(photos.added, ['host-1:a.jpg', 'host-1:b.jpg']);
      final state = _state(container);
      expect(state.photos, hasLength(3));
      expect(state.photos.last.photoId, 'old');
      expect(state.uploads, isEmpty);
      expect(state.canAdd, isFalse);
      expect(state.isFull, isTrue);
    },
  );

  test('shows upload progress while a photo is on its way', () async {
    final photos = _Photos(_album())..pending['a.jpg'] = Completer<void>();
    final container = await _container(photos, _Uploads([_file('a.jpg')]));

    final adding = container
        .read(eventPhotosControllerProvider('event-1').notifier)
        .addPhotos();
    await container.pump();

    final upload = _state(container).uploads.single;
    expect(upload.stage, EventPhotoUploadStage.uploading);
    expect(upload.progress, 0.5);

    photos.pending['a.jpg']!.complete();
    await adding;
    expect(_state(container).uploads, isEmpty);
    expect(_state(container).photos, hasLength(1));
  });

  test('a failed upload stays visible, retries under the same id and can be '
      'dismissed', () async {
    final photos = _Photos(_album())..failures['a.jpg'] = StateError('offline');
    final container = await _container(photos, _Uploads([_file('a.jpg')]));
    final controller = container.read(
      eventPhotosControllerProvider('event-1').notifier,
    );

    await controller.addPhotos();
    final failed = _state(container).uploads.single;
    expect(failed.stage, EventPhotoUploadStage.failed);
    expect(_state(container).photos, isEmpty);

    await controller.retry(failed.photoId);
    expect(_state(container).uploads, isEmpty);
    expect(_state(container).photos.single.photoId, failed.photoId);

    photos.failures['b.jpg'] = StateError('offline');
    final second = await _container(photos, _Uploads([_file('b.jpg')]));
    final secondController = second.read(
      eventPhotosControllerProvider('event-1').notifier,
    );
    await secondController.addPhotos();
    secondController.dismiss(_state(second).uploads.single.photoId);
    expect(_state(second).uploads, isEmpty);
  });

  test('removing a photo drops it from the album', () async {
    final photos = _Photos(_album(photos: [_photo('one'), _photo('two')]));
    final container = await _container(photos, _Uploads(const []));

    await container
        .read(eventPhotosControllerProvider('event-1').notifier)
        .remove('one');

    expect(photos.removed, ['one']);
    expect(_state(container).photos.map((photo) => photo.photoId), ['two']);
  });

  test('a guest adds photos up to their own limit', () async {
    final photos = _Photos(
      _album(
        access: EventHostPhotoAccess.guest,
        maxPhotos: 2,
        photos: [_photo('host'), _photo('mine', mine: true, fromGuest: true)],
      ),
    );
    final uploads = _Uploads([_file('a.jpg')]);
    final container = await _container(photos, uploads);

    await container
        .read(eventPhotosControllerProvider('event-1').notifier)
        .addPhotos();

    expect(uploads.limit, 1);
    expect(photos.asGuest, [true]);
    expect(_state(container).isFull, isTrue);
  });

  test('nobody can add once the event stops taking photos', () async {
    final photos = _Photos(
      _album(access: EventHostPhotoAccess.guest, open: false),
    );
    final uploads = _Uploads([_file('a.jpg')]);
    final container = await _container(photos, uploads);

    await container
        .read(eventPhotosControllerProvider('event-1').notifier)
        .addPhotos();

    expect(uploads.limit, isNull);
    expect(photos.added, isEmpty);
  });

  test('a photo the check refuses is not sent again', () async {
    final photos = _Photos(_album(access: EventHostPhotoAccess.guest))
      ..failures['a.jpg'] = FirebaseFunctionsException(
        code: 'failed-precondition',
        message: 'Refused',
        details: const {'reason': 'photo_refused'},
      );
    final container = await _container(photos, _Uploads([_file('a.jpg')]));
    final controller = container.read(
      eventPhotosControllerProvider('event-1').notifier,
    );

    await controller.addPhotos();
    final refused = _state(container).uploads.single;
    expect(refused.stage, EventPhotoUploadStage.refused);
    await controller.retry(refused.photoId);

    expect(photos.added, isEmpty);
    expect(_state(container).uploads.single, refused);
  });

  test('the host shows a held photo', () async {
    final photos = _Photos(
      _album(photos: [_photo('held', held: true, fromGuest: true)]),
    );
    final container = await _container(photos, _Uploads(const []));
    expect(_state(container).waitingForHost, 1);

    await container
        .read(eventPhotosControllerProvider('event-1').notifier)
        .show('held');

    expect(photos.shown, ['held']);
    expect(_state(container).waitingForHost, 0);
  });

  test('a reported photo leaves a guest only once it is hidden', () async {
    final photos = _Photos(
      _album(access: EventHostPhotoAccess.guest, photos: [_photo('one')]),
    );
    final container = await _container(photos, _Uploads(const []));
    final controller = container.read(
      eventPhotosControllerProvider('event-1').notifier,
    );

    expect(await controller.report('one', 'other'), isFalse);
    expect(_state(container).photos, hasLength(1));

    photos.hidesReported = true;
    expect(await controller.report('one', 'privacy'), isTrue);
    expect(_state(container).photos, isEmpty);
    expect(photos.reported, ['one:other', 'one:privacy']);
  });

  test('image links that ran out are read again, others are not', () async {
    final photos = _Photos(_album(photos: [_photo('one')]));
    final container = await _container(photos, _Uploads(const []));
    final controller = container.read(
      eventPhotosControllerProvider('event-1').notifier,
    );
    await controller.refreshExpired();
    expect(photos.listed, 1);

    final late = _Photos(
      _album(photos: [_photo('one')], urlsExpireAt: DateTime(2020)),
    );
    final second = await _container(late, _Uploads(const []));
    await second
        .read(eventPhotosControllerProvider('event-1').notifier)
        .refreshExpired();
    expect(late.listed, 2);
  });
}
