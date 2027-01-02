import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/photos/event_photos_section.dart';
import 'package:catch_pages/event/photos/event_photos_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

EventHostPhoto _photo(String id, {bool held = false, bool fromGuest = false}) =>
    EventHostPhoto(
      photoId: id,
      thumbnailUrl: '',
      displayUrl: '',
      width: 1200,
      height: 1600,
      uploadedByUid: 'host-1',
      createdAt: DateTime(2026, 11, 12),
      held: held,
      fromGuest: fromGuest,
    );

EventPhotosState _state({
  List<EventHostPhoto> photos = const [],
  List<EventPhotoUpload> uploads = const [],
  int maxPhotos = 100,
  EventHostPhotoAccess access = EventHostPhotoAccess.host,
  bool open = true,
  bool guestPhotos = true,
}) => EventPhotosState(
  album: EventHostPhotoAlbum(
    eventId: 'event-1',
    organizerName: 'Saturday Supper Club',
    access: access,
    open: open,
    guestPhotos: guestPhotos,
    maxPhotos: maxPhotos,
    photos: photos,
    urlsExpireAt: DateTime(2026, 11, 12, 1),
  ),
  uploads: uploads,
);

class _Calls {
  int add = 0;
  final opened = <String>[];
  final retried = <String>[];
  final dismissed = <String>[];
}

Future<_Calls> _pump(
  WidgetTester tester,
  EventPhotosState? state, {
  double textScale = 1,
  bool online = true,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: CatchRoot(
        child: CatchScreen(
          body: CatchPageBody(
            child: EventPhotosSection(
              state: state,
              online: online,
              onAdd: () => calls.add++,
              onOpen: (photo) => calls.opened.add(photo.photoId),
              onRetry: calls.retried.add,
              onDismiss: calls.dismissed.add,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return calls;
}

void main() {
  testWidgets('before any photo the section invites the host to add some', (
    tester,
  ) async {
    final calls = await _pump(tester, _state());

    expect(find.text('Photos for your guests'), findsOneWidget);
    expect(
      find.text(
        'Share a few moments from the event. Only guests who checked in see '
        'them.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Add photos'));
    expect(calls.add, 1);
  });

  testWidgets('shared photos sit in a rail and a tap opens one', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _state(photos: [_photo('one'), _photo('two')]),
    );

    expect(find.byKey(const ValueKey('event-photos-rail')), findsOneWidget);
    expect(
      find.bySemanticsLabel('Photo 2 of 2. Opens full screen.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Only guests who checked in see these. We remove the location from '
        'every photo.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('event-photo-two')));
    expect(calls.opened, ['two']);
  });

  testWidgets('uploads show progress; a failed one offers retry and dismiss', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _state(
        uploads: [
          const EventPhotoUpload(
            photoId: 'up-1',
            stage: EventPhotoUploadStage.uploading,
            progress: 0.4,
          ),
          const EventPhotoUpload(
            photoId: 'up-2',
            stage: EventPhotoUploadStage.sharing,
            progress: 1,
          ),
          const EventPhotoUpload(
            photoId: 'up-3',
            stage: EventPhotoUploadStage.failed,
          ),
        ],
      ),
    );

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('event-photos-rows')),
        matching: find.byType(EventPhotoUploadRow),
      ),
      findsNWidgets(3),
      reason: 'The rows share one box under the photos.',
    );
    expect(find.textContaining('Share a few moments'), findsNothing);
    expect(find.text('Uploading 40%'), findsOneWidget);
    expect(find.text('Checking and sharing'), findsOneWidget);
    expect(find.text('Didn’t upload'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(calls.retried, ['up-3']);
    await tester.tap(find.text('Didn’t upload'));
    expect(calls.dismissed, ['up-3']);
  });

  testWidgets('a full event shows its count instead of the add action', (
    tester,
  ) async {
    await _pump(tester, _state(photos: [_photo('one')], maxPhotos: 1));

    expect(find.text('Add photos'), findsNothing);
    expect(find.text('1 of 1'), findsOneWidget);
    expect(find.text('You’ve added the most photos you can.'), findsOneWidget);
  });

  testWidgets('the host sees which photos wait and which came from a guest', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(
        photos: [
          _photo('one', held: true, fromGuest: true),
          _photo('two', fromGuest: true),
        ],
      ),
    );
    expect(
      find.text('1 photo is waiting for you. Guests can’t see it yet.'),
      findsOneWidget,
    );
    expect(find.text('Not shown yet'), findsOneWidget);
    expect(find.text('From a guest'), findsOneWidget);
  });

  testWidgets('a guest adds photos, or only sees the host’s', (tester) async {
    await _pump(tester, _state(access: EventHostPhotoAccess.guest));
    expect(find.text('No photos yet. Add the first one.'), findsOneWidget);
    expect(find.text('Add photos'), findsOneWidget);

    await _pump(
      tester,
      _state(
        access: EventHostPhotoAccess.guest,
        open: false,
        guestPhotos: false,
        photos: [_photo('one')],
      ),
    );
    expect(find.text('Photos from the host'), findsOneWidget);
    expect(find.text('Shared with everyone who came.'), findsOneWidget);
    expect(find.text('Add photos'), findsNothing);
  });

  testWidgets('a refused photo says so and can only be dismissed', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _state(
        access: EventHostPhotoAccess.guest,
        uploads: [
          const EventPhotoUpload(
            photoId: 'up-1',
            stage: EventPhotoUploadStage.refused,
          ),
        ],
      ),
    );
    expect(
      find.text('This photo can’t be shared. Choose another one.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsNothing);
    await tester.tap(find.text('Dismiss'));
    expect(calls.dismissed, ['up-1']);
  });

  testWidgets('offline, photos stay and adding waits', (tester) async {
    final calls = await _pump(
      tester,
      _state(photos: [_photo('one')]),
      online: false,
    );
    expect(
      find.text('You’re offline. You can add photos once you’re back.'),
      findsOneWidget,
    );
    await tester.tapAt(tester.getCenter(find.text('Add photos')));
    expect(calls.add, 0);
    await tester.tap(find.byKey(const ValueKey('event-photo-one')));
    expect(calls.opened, ['one']);
  });

  testWidgets('loading and large text render without overflow', (tester) async {
    await _pump(tester, null);
    expect(find.text('Photos'), findsOneWidget);
    await _pump(
      tester,
      _state(
        photos: [_photo('one')],
        uploads: [
          const EventPhotoUpload(
            photoId: 'up-1',
            stage: EventPhotoUploadStage.failed,
          ),
        ],
      ),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}
