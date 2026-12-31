import 'dart:async';

import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/event_private_access.dart';
import 'package:catch_events/domain/event_public_details.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_events/domain/women_led.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/edit_event_screen.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/create/create_live_screen_support.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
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
    EventEdit? kept,
    WomenLed? organizerWomenLed,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeEventRepository();
    await pumpEventsTestApp(
      tester,
      EditEventScreen(
        organizer: buildOrganizer(
          id: event.organizerId,
        ).copyWith(womenLed: organizerWomenLed),
        event: event,
        kept: kept,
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

  /// Reviews the changes and, unless a field still needs something,
  /// publishes them.
  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('edit-event-review')));
    await pumpFeatureUi(tester);
    final publish = find.byKey(const ValueKey('edit-event-publish'));
    if (publish.evaluate().isEmpty) return;
    await tester.tap(publish);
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

  testWidgets('removing the route takes the distances measured on it', (
    tester,
  ) async {
    final base = event();
    final repository = await pump(
      tester,
      base.copyWith(
        eventFormat: EventFormatSnapshot.fromActivityKind(
          ActivityKind.socialRun,
          activityDetails: {
            'routePlan': RouteEventPlan.socialRun
                .copyWith(
                  path: const [
                    RoutePoint(latitude: 19.076, longitude: 72.8777),
                    RoutePoint(latitude: 19.08, longitude: 72.88),
                  ],
                )
                .toJson(),
          },
        ),
        itinerary: const [
          EventItineraryItem(
            id: 'regroup',
            kind: EventItineraryKind.gather,
            offsetMinutes: 20,
            title: 'Regroup',
            routeDistanceMeters: 1500,
          ),
        ],
      ),
    );

    final toggle = find.byKey(
      CreateEventFormKeys.routePlanEnabled,
      skipOffstage: false,
    );
    await tester.ensureVisible(toggle);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    await save(tester);

    final saved = repository.updatedEvent!;
    expect(saved.eventFormat.routePlan, isNull);
    expect(saved.itinerary.single.title, 'Regroup');
    expect(saved.itinerary.single.routeDistanceMeters, isNull);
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

  testWidgets('an event says it is women-led, or not, or follows the page', (
    tester,
  ) async {
    // Bookings lock who can come, never who hosts.
    final repository = await pump(
      tester,
      event(bookedCount: 1).copyWith(womenLed: const WomenLed(value: false)),
      organizerWomenLed: const WomenLed(value: true),
    );
    expect(find.text('Same as your page: yes'), findsOneWidget);
    expect(
      find.text(
        'Whether women lead or host this event. It never limits who can come.',
      ),
      findsOneWidget,
    );
    Future<void> pick(String choice) async {
      final chip = find.byKey(ValueKey('edit-women-led-$choice'));
      await tester.ensureVisible(chip);
      await tester.pump();
      await tester.tap(chip);
      await tester.pump();
    }

    await pick('true');
    expect(find.text('Review 1 change'), findsOneWidget);
    await pick('false');
    expect(find.text('Nothing changed'), findsOneWidget);
    await pick('same');
    await save(tester);
    expect(repository.updatedEventIncludeWomenLed, isTrue);
    expect(repository.updatedEvent!.womenLed, const WomenLed());
  });

  testWidgets('other changes leave women-led alone', (tester) async {
    final repository = await pump(tester, event());
    await enter(tester, const ValueKey('create-name'), 'Monsoon miles');
    await save(tester);
    expect(repository.updatedEventIncludeWomenLed, isFalse);
  });

  testWidgets('once an admin turned women-led off the event says so and '
      'offers no choice', (tester) async {
    final before = editDraftFromEvent(event(), savedAt: now());
    for (final (organizer, own) in const [
      (WomenLed(value: false, lockedByAdmin: true), null),
      (null, WomenLed(value: false, lockedByAdmin: true)),
    ]) {
      await pump(
        tester,
        event().copyWith(womenLed: own),
        organizerWomenLed: organizer,
        // A yes kept from before goes, and nothing says a booking did it.
        kept: EventEdit(
          eventId: 'hosted-event',
          organizerId: event().organizerId,
          savedAt: now(),
          before: before,
          after: before.copyWith(womenLed: true),
        ),
      );
      expect(find.textContaining('reviewed this label'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-women-led-true')), findsNothing);
      expect(find.text('Nothing changed'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-event-dropped')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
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

  group('changes', () {
    Future<EventEdit?> keptOnPhone() async =>
        (await EventEditRepository(ErrorLogger(), now: now)
            .watch(organizerId: event().organizerId, userId: 'host-1')
            .first)['hosted-event'];

    testWidgets('are kept on the phone, and guests see none of them', (
      tester,
    ) async {
      final repository = await pump(tester, event());
      expect(find.text('Nothing changed'), findsOneWidget);
      await enter(tester, const ValueKey('create-name'), 'Monsoon miles');
      expect(find.text('Review 1 change'), findsOneWidget);
      await tester.pump(CatchMotion.searchDebounce);
      await pumpFeatureUi(tester);
      final kept = await tester.runAsync(keptOnPhone);
      expect(kept!.changed, {EventEditField.name});
      expect(repository.updatedEvent, isNull);

      // Typing the old name back leaves nothing to keep.
      await enter(tester, const ValueKey('create-name'), 'Seafront social run');
      expect(find.text('Nothing changed'), findsOneWidget);
      await tester.pump(CatchMotion.searchDebounce);
      await pumpFeatureUi(tester);
      expect(await tester.runAsync(keptOnPhone), isNull);
    });

    testWidgets('the review shows each beside what guests see, and who hears', (
      tester,
    ) async {
      final repository = await pump(
        tester,
        event(bookedCount: 24).copyWith(waitlistedCount: 3),
      );
      await enter(tester, CreateEventFormKeys.meetingPoint, 'New gate');
      await enter(
        tester,
        const ValueKey('create-description'),
        'Updated route notes',
      );
      await tester.tap(find.byKey(const ValueKey('edit-event-review')));
      await pumpFeatureUi(tester);
      expect(find.text('Was: Old gate'), findsOneWidget);
      expect(find.text('Was: Old description'), findsOneWidget);
      expect(find.text('27 people, once'), findsOneWidget);
      // The description only shows on the page.
      expect(find.text('Guests hear'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('edit-event-not-yet')));
      await pumpFeatureUi(tester);
      expect(repository.updatedEvent, isNull);
      expect(find.text('Review 2 changes'), findsOneWidget);
    });

    testWidgets('come back over what a teammate changed meanwhile', (
      tester,
    ) async {
      final before = editDraftFromEvent(event(), savedAt: now());
      final repository = await pump(
        tester,
        event().copyWith(description: 'A teammate wrote this'),
        kept: EventEdit(
          eventId: 'hosted-event',
          organizerId: event().organizerId,
          savedAt: now(),
          before: before,
          after: before.copyWith(name: 'Monsoon miles', price: '250'),
        ),
      );
      expect(find.text('Review 2 changes'), findsOneWidget);
      await save(tester);
      final updated = repository.updatedEvent!;
      expect(updated.name, 'Monsoon miles');
      expect(updated.priceInPaise, 25000);
      expect(updated.description, 'A teammate wrote this');
      expect(await tester.runAsync(keptOnPhone), isNull);
    });

    testWidgets('that a booking ruled out are left out, and named', (
      tester,
    ) async {
      final before = editDraftFromEvent(event(), savedAt: now());
      await pump(
        tester,
        event(bookedCount: 1),
        kept: EventEdit(
          eventId: 'hosted-event',
          organizerId: event().organizerId,
          savedAt: now(),
          before: before,
          after: before.copyWith(
            name: 'Monsoon miles',
            eventLocalStartTime: '09:30',
            price: '250',
          ),
        ),
      );
      expect(
        find.text('These stay as they are now: Date and time, Price.'),
        findsOneWidget,
      );
      expect(find.text('Review 1 change'), findsOneWidget);
    });

    testWidgets('can be thrown away', (tester) async {
      final repository = await pump(tester, event());
      await enter(tester, const ValueKey('create-name'), 'Monsoon miles');
      await tester.pump(CatchMotion.searchDebounce);
      await tester.tap(find.text('Discard'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Discard changes'));
      await pumpFeatureUi(tester);
      expect(await tester.runAsync(keptOnPhone), isNull);
      expect(repository.updatedEvent, isNull);
    });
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
