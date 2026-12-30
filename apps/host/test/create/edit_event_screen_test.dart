import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/event_private_access.dart';
import 'package:catch_events/domain/event_public_details.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/edit_event_screen.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/create/create_live_screen_support.dart';

void main() {
  final start = DateTime(2026, 5, 22, 7);
  DateTime now() => DateTime(2026, 5, 21, 9);

  Event event({int? bookedCount}) => buildEvent(
    id: 'hosted-event',
    name: 'Seafront social run',
    startTime: start,
    endTime: start.add(const Duration(hours: 1)),
    meetingPoint: 'Old gate',
    startingPointLat: 19.076,
    startingPointLng: 72.8777,
    description: 'Old description',
    bookedCount: bookedCount,
  );

  Future<FakeEventRepository> pump(
    WidgetTester tester,
    Event event, {
    String? inviteCode,
    FakeEventImages? images,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeEventRepository();
    await pumpEventsTestApp(
      tester,
      EditEventScreen(
        organizer: buildOrganizer(id: event.organizerId),
        event: event,
        now: now,
        enableNetworkTiles: false,
      ),
      signedInUid: 'host-1',
      overrides: [
        eventRepositoryProvider.overrideWith((ref) => repository),
        imageUploadRepositoryProvider.overrideWithValue(
          images ?? FakeEventImages(),
        ),
        watchEventPrivateAccessProvider(event.id).overrideWith(
          (ref) => Stream.value(
            inviteCode == null
                ? null
                : EventPrivateAccess(
                    id: 'access-1',
                    eventId: event.id,
                    organizerId: event.organizerId,
                    inviteCode: inviteCode,
                    createdAt: start,
                  ),
          ),
        ),
      ],
    );
    await tester.pump();
    return repository;
  }

  Future<void> enter(WidgetTester tester, Key key, String value) async {
    final field = find.descendant(
      of: find.byKey(key, skipOffstage: false),
      matching: find.byType(TextField, skipOffstage: false),
    );
    await tester.ensureVisible(field);
    await tester.pump();
    await tester.enterText(field, value);
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save changes'));
    await pumpFeatureUi(tester);
  }

  testWidgets('saves host-editable details through updateEvent', (
    tester,
  ) async {
    final repository = await pump(tester, event());

    expect(find.text('Edit event'), findsOneWidget);
    expect(find.text('Published event', skipOffstage: false), findsOneWidget);
    expect(
      find.byKey(const ValueKey('create-starts'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(CreateEventFormKeys.cohortCapsToggle, skipOffstage: false),
      findsOneWidget,
    );

    await enter(tester, const ValueKey('create-name'), 'Monsoon miles');
    await enter(tester, CreateEventFormKeys.meetingPoint, 'New gate');
    await enter(tester, const ValueKey('create-distance'), '7.5');
    await enter(
      tester,
      const ValueKey('create-description'),
      'Updated route notes',
    );
    await enter(
      tester,
      CreateEventFormKeys.accessibility,
      'Step-free entrance',
    );
    await enter(tester, CreateEventFormKeys.included, 'Water and a guide');
    final fast = find.text('Fast', skipOffstage: false);
    await tester.ensureVisible(fast);
    await tester.pump();
    await tester.tap(fast);
    await tester.pump();

    await save(tester);

    final updated = repository.updatedEvent!;
    expect(updated.id, 'hosted-event');
    expect(updated.name, 'Monsoon miles');
    expect(updated.meetingPoint, 'New gate');
    expect(updated.distanceKm, 7.5);
    expect(updated.pace, PaceLevel.fast);
    expect(updated.description, 'Updated route notes');
    expect(updated.eventFormat.accessibilityNotes, 'Step-free entrance');
    expect(updated.eventFormat.includedNotes, 'Water and a guide');
    expect(updated.startTime, start);
    expect(updated.endTime, start.add(const Duration(hours: 1)));
    expect(updated.startingPointLat, 19.076);
    expect(repository.updatedEventIncludePolicy, isTrue);
  });

  testWidgets('a run without a route can add one and save it', (tester) async {
    final repository = await pump(tester, event());

    final toggle = find.byKey(
      CreateEventFormKeys.routePlanEnabled,
      skipOffstage: false,
    );
    expect(toggle, findsOneWidget);
    await tester.ensureVisible(toggle);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();

    await save(tester);

    expect(
      repository.updatedEvent!.eventFormat.routePlan,
      RouteEventPlan.socialRun,
    );
  });

  testWidgets('an event that does not move offers no route', (tester) async {
    await pump(
      tester,
      buildEvent(
        id: 'quiz-night',
        name: 'Quiz night',
        startTime: start,
        endTime: start.add(const Duration(hours: 2)),
        meetingPoint: 'Back room',
        startingPointLat: 19.076,
        startingPointLng: 72.8777,
        eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.pubQuiz),
      ),
    );

    expect(
      find.byKey(CreateEventFormKeys.routePlanEnabled, skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('an invite-only event keeps its code and needs one to save', (
    tester,
  ) async {
    final inviteOnly = event().copyWith(
      eventPolicy: EventPolicyBundle.inviteOnlyEvent(
        capacityLimit: 20,
        basePriceInPaise: 0,
      ),
    );
    final repository = await pump(tester, inviteOnly, inviteCode: 'SOCIAL2026');

    expect(find.text('SOCIAL2026', skipOffstage: false), findsOneWidget);
    await enter(tester, const ValueKey('edit-invite-code-1'), 'ab');
    await save(tester);
    expect(repository.updatedEvent, isNull);

    await enter(tester, const ValueKey('edit-invite-code-1'), 'SEAFACE');
    await save(tester);

    expect(repository.updatedEventInviteCode, 'SEAFACE');
    expect(
      repository.updatedEvent!.effectiveEventPolicy.usesInviteOnly,
      isTrue,
    );
  });

  testWidgets('bookings lock the schedule and the policy', (tester) async {
    final repository = await pump(tester, event(bookedCount: 1));

    expect(find.text('Schedule locked', skipOffstage: false), findsOneWidget);
    expect(
      find.byKey(const ValueKey('create-starts'), skipOffstage: false),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('create-locked-schedule'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('edit-policy-locked'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(CreateEventFormKeys.price, skipOffstage: false),
      findsNothing,
    );

    await enter(tester, CreateEventFormKeys.meetingPoint, 'New gate');
    await save(tester);

    expect(repository.updatedEvent!.meetingPoint, 'New gate');
    expect(repository.updatedEventIncludePolicy, isFalse);
  });

  testWidgets('a cancelled event cannot be changed or saved', (tester) async {
    await pump(
      tester,
      event().copyWith(
        status: EventLifecycleStatus.cancelled,
        cancelledAt: start.subtract(const Duration(days: 1)),
      ),
    );

    expect(find.text('Cancelled event', skipOffstage: false), findsOneWidget);
    final name = tester.widget<CatchField>(
      find.byKey(const ValueKey('create-name'), skipOffstage: false),
    );
    expect(name.enabled, isFalse);
    final dock = tester.widget<CatchDock>(find.byType(CatchDock));
    expect(dock.primary!.onPressed, isNull);
  });

  testWidgets('required fields stop the save and say why', (tester) async {
    final repository = await pump(tester, event());

    await enter(tester, CreateEventFormKeys.meetingPoint, '');
    await enter(tester, const ValueKey('create-distance'), '');
    await save(tester);

    expect(find.text('Required', skipOffstage: false), findsNWidgets(2));
    expect(repository.updatedEvent, isNull);
  });

  group('photos', () {
    Event withPhotos(List<String> names) => event().copyWith(
      photoUrl: names.isEmpty ? null : uploadedPhoto(names.first).url,
      eventPhotos: [
        for (final (index, name) in names.indexed)
          uploadedPhoto(name, position: index),
      ],
    );

    Finder tile(String name) => find.byKey(
      ValueKey<String>('ordered_photo_grid_${uploadedPhoto(name).url}'),
    );

    Future<void> choose(
      WidgetTester tester,
      String photo,
      EventPhotoAction action,
    ) async {
      await tester.tap(tile(photo));
      await pumpFeatureUi(tester);
      await tester.tap(
        find.byKey(ValueKey<String>('event-photo-${action.name}')),
      );
      await pumpFeatureUi(tester);
    }

    List<String> sent(FakeEventRepository repository) => [
      for (final photo in repository.updatedEvent!.eventPhotos)
        photoName(photo.url),
    ];

    testWidgets('moves and removals go out with Save', (tester) async {
      final repository = await pump(
        tester,
        withPhotos(['a.jpg', 'b.jpg', 'c.jpg']),
      );
      await choose(tester, 'c.jpg', EventPhotoAction.cover);
      await choose(tester, 'a.jpg', EventPhotoAction.remove);
      expect(repository.updatedEvent, isNull);

      await save(tester);
      expect(sent(repository), ['c.jpg', 'b.jpg']);
      expect(
        [for (final p in repository.updatedEvent!.eventPhotos) p.position],
        [0, 1],
      );
      expect(repository.updatedEvent!.photoUrl, uploadedPhoto('c.jpg').url);
    });

    testWidgets('the last photo can go', (tester) async {
      final repository = await pump(tester, withPhotos(['a.jpg']));
      await choose(tester, 'a.jpg', EventPhotoAction.remove);
      await save(tester);
      expect(sent(repository), isEmpty);
      expect(repository.updatedEvent!.photoUrl, isNull);
    });

    testWidgets('new ones upload, Save waits, and only failures are retried', (
      tester,
    ) async {
      final images = FakeEventImages()
        ..picks = ['b.jpg', 'c.jpg']
        ..failing.add('b.jpg')
        ..gate = Completer<void>();
      final repository = await pump(
        tester,
        withPhotos(['a.jpg']),
        images: images,
      );
      await tester.tap(find.byKey(const ValueKey('create-add-photo')));
      await tester.pump();
      final dock = tester.widget<CatchDock>(find.byType(CatchDock));
      expect(dock.primary!.onPressed, isNull);

      images.gate!.complete();
      await pumpFeatureUi(tester);
      expect(find.text('1 photo wasn’t added.'), findsOneWidget);
      expect(tile('c.jpg'), findsOneWidget);

      images
        ..failing.clear()
        ..uploads.clear();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('create-photos-retry')),
          matching: find.text('Retry'),
        ),
      );
      await pumpFeatureUi(tester);
      expect(images.uploads, ['b.jpg']);
      await save(tester);
      expect(sent(repository), ['a.jpg', 'c.jpg', 'b.jpg']);
      expect(images.deletedStoragePaths, isEmpty);
    });

    testWidgets('leaving while one uploads changes nothing', (tester) async {
      final images = FakeEventImages()
        ..picks = ['b.jpg']
        ..gate = Completer<void>();
      final repository = await pump(
        tester,
        withPhotos(['a.jpg']),
        images: images,
      );
      await tester.tap(find.byKey(const ValueKey('create-add-photo')));
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      images.gate!.complete();
      await pumpFeatureUi(tester);
      expect(repository.updatedEvent, isNull);
      expect(tester.takeException(), isNull);
    });

    for (final (name, error) in [
      ('refused', StateError('This event changed. Open it again.')),
      ('lost', TimeoutException('no answer')),
    ]) {
      testWidgets('a $name save keeps the change for the next try', (
        tester,
      ) async {
        final repository = await pump(tester, withPhotos(['a.jpg', 'b.jpg']));
        await choose(tester, 'a.jpg', EventPhotoAction.remove);
        repository.updateEventError = error;
        await save(tester);
        expect(repository.updatedEvent, isNull);
        expect(tile('a.jpg'), findsNothing);
        expect(tile('b.jpg'), findsOneWidget);

        repository.updateEventError = null;
        await save(tester);
        expect(sent(repository), ['b.jpg']);
      });
    }

    testWidgets('a cancelled event only shows them', (tester) async {
      await pump(
        tester,
        withPhotos(['a.jpg']).copyWith(
          status: EventLifecycleStatus.cancelled,
          cancelledAt: start.subtract(const Duration(days: 1)),
        ),
      );
      expect(find.byKey(const ValueKey('create-add-photo')), findsNothing);
      await tester.tap(tile('a.jpg'));
      await pumpFeatureUi(tester);
      expect(find.byType(CatchSheet), findsNothing);
    });
  });
}
