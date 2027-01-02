import 'dart:async';

import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/photos/event_photos_live_section.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

EventHostPhoto _photo(
  int index, {
  bool mine = false,
  bool fromGuest = false,
  EventPhotoHeldReason? held,
}) => EventHostPhoto(
  photoId: 'photo-$index',
  thumbnailUrl: '',
  displayUrl: '',
  width: 1200,
  height: 1600,
  uploadedByUid: 'person-$index',
  createdAt: DateTime(2026, 11, 12, 0, index),
  mine: mine,
  fromGuest: fromGuest,
  held: held != null,
  heldReason: held,
);

class _Photos extends Fake implements EventHostPhotosRepository {
  _Photos(this.access, this.photos);

  final EventHostPhotoAccess access;
  final List<EventHostPhoto> photos;
  Object? failure;
  Object? refusal;
  Completer<void>? removing;
  bool hidesReported = false;
  final calls = <String>[];

  @override
  Future<EventHostPhotoAlbum> listPhotos(String eventId) async {
    if (failure case final failure?) throw failure;
    return EventHostPhotoAlbum(
      eventId: eventId,
      organizerName: 'Saturday Supper Club',
      access: access,
      maxPhotos: 20,
      photos: photos,
      urlsExpireAt: DateTime(2100),
      guestPhotos: true,
    );
  }

  @override
  Future<void> deletePhoto({
    required String eventId,
    required String photoId,
  }) async {
    calls.add('remove $photoId');
    await removing?.future;
  }

  @override
  Future<EventHostPhoto> showPhoto({
    required String eventId,
    required String photoId,
  }) async {
    calls.add('show $photoId');
    return _photo(int.parse(photoId.split('-').last), fromGuest: true);
  }

  @override
  Future<bool> reportPhoto({
    required String eventId,
    required String photoId,
    required String reasonCode,
  }) async {
    calls.add('report $photoId $reasonCode');
    if (refusal case final refusal?) throw refusal;
    return hidesReported;
  }
}

Future<void> _pump(WidgetTester tester, _Photos photos) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      observers: [FailedReadRecorder()],
      overrides: [
        eventHostPhotosRepositoryProvider.overrideWithValue(photos),
        isObviouslyOfflineProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CatchRoot(
          child: CatchScreen(
            body: CatchPageBody(
              child: EventPhotosLiveSection(eventId: 'event-1'),
            ),
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _open(WidgetTester tester, int index) async {
  await tester.tap(find.byKey(ValueKey<String>('event-photo-photo-$index')));
  await pumpFeatureUi(tester);
}

const _viewer = ValueKey<String>('event-photo-viewer');
const _remove = ValueKey<String>('event-photo-remove');

void main() {
  testWidgets('starts on the tapped photo, swipes and closes', (tester) async {
    await _pump(
      tester,
      _Photos(EventHostPhotoAccess.guest, [_photo(0), _photo(1), _photo(2)]),
    );
    await _open(tester, 1);
    expect(find.text('2 of 3'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
    expect(find.byKey(_remove), findsNothing);

    await tester.fling(find.byKey(_viewer), const Offset(-400, 0), 1000);
    await pumpFeatureUi(tester);
    expect(find.text('3 of 3'), findsOneWidget);

    await tester.tap(findByTooltip('Close photos'));
    await pumpFeatureUi(tester);
    expect(find.byKey(_viewer), findsNothing);
  });

  testWidgets('the host shows a held photo, then can remove it', (
    tester,
  ) async {
    final photos = _Photos(EventHostPhotoAccess.host, [
      _photo(0, fromGuest: true, held: EventPhotoHeldReason.flagged),
    ]);
    await _pump(tester, photos);
    await _open(tester, 0);
    expect(
      find.text('Our automatic check wasn’t sure about this photo.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Show to guests'));
    await pumpFeatureUi(tester);
    expect(find.text('Show to guests'), findsNothing);

    await tester.tap(find.byKey(_remove));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Remove').hitTestable().at(0));
    await pumpFeatureUi(tester);
    expect(photos.calls, ['show photo-0', 'remove photo-0']);
    // Nothing is left to look at.
    expect(find.byKey(_viewer), findsNothing);
  });

  testWidgets('only the button of the change on its way spins', (tester) async {
    final photos = _Photos(EventHostPhotoAccess.guest, [
      _photo(
        0,
        mine: true,
        fromGuest: true,
        held: EventPhotoHeldReason.flagged,
      ),
    ])..removing = Completer<void>();
    await _pump(tester, photos);
    await _open(tester, 0);
    await tester.tap(find.byKey(_remove));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Remove').hitTestable().last);
    await pumpFeatureUi(tester);
    expect(photos.calls, ['remove photo-0']);
    expect(
      tester.widget<CatchButton>(find.byKey(_remove)).status,
      CatchButtonStatus.loading,
    );
    photos.removing!.complete();
    await pumpFeatureUi(tester);
  });

  testWidgets('a guest removes their own photo and reports others', (
    tester,
  ) async {
    final photos = _Photos(EventHostPhotoAccess.guest, [
      _photo(0, mine: true, fromGuest: true),
      _photo(1, fromGuest: true),
    ])..hidesReported = true;
    await _pump(tester, photos);
    await _open(tester, 0);
    expect(find.byKey(_remove), findsOneWidget);
    expect(find.text('Report'), findsNothing);

    await tester.fling(find.byKey(_viewer), const Offset(-400, 0), 1000);
    await pumpFeatureUi(tester);
    expect(find.byKey(_remove), findsNothing);
    await tester.tap(find.text('Report'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('I’m in it and don’t want to be'));
    await pumpFeatureUi(tester);

    expect(photos.calls, ['report photo-1 privacy']);
    expect(find.text('2 of 2'), findsNothing);
  });

  testWidgets(
    'a report that fails says so under the photo until the next one',
    (tester) async {
      final photos = _Photos(EventHostPhotoAccess.guest, [
        _photo(0, fromGuest: true),
        _photo(1, fromGuest: true),
      ])..refusal = StateError('offline');
      await _pump(tester, photos);
      await _open(tester, 0);
      await tester.tap(find.text('Report'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('I’m in it and don’t want to be'));
      await pumpFeatureUiFor(tester, const Duration(seconds: 30));
      final notice = find.descendant(
        of: find.byType(CatchDock),
        matching: find.byType(CatchNotice),
      );
      expect(notice, findsOneWidget);

      await tester.fling(find.byKey(_viewer), const Offset(-400, 0), 1000);
      await pumpFeatureUi(tester);
      expect(notice, findsNothing);
    },
  );

  testWidgets('the section hides from someone who may not see photos', (
    tester,
  ) async {
    await _pump(tester, _Photos(EventHostPhotoAccess.none, const []));
    expect(find.byKey(const ValueKey('event-photos')), findsNothing);
  });

  testWidgets('photos that can’t load say so and load again', (tester) async {
    final photos = _Photos(EventHostPhotoAccess.guest, [_photo(0)])
      ..failure = StateError('unreachable');
    await _pump(tester, photos);
    expect(find.byKey(const ValueKey('event-photo-photo-0')), findsNothing);

    photos.failure = null;
    await tester.tap(find.byType(CatchButton));
    await pumpFeatureUi(tester);
    expect(find.byKey(const ValueKey('event-photo-photo-0')), findsOneWidget);
  });
}
