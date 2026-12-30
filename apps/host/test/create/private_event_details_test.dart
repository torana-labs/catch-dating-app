import 'dart:async';
import 'dart:convert';

import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_details_journal.dart';
import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_media_service.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'private_event_details_test_support.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'photo upload locks duplicate edits and retries the exact attachment',
    () async {
      final upload = Completer<EventPhotoUploads>();
      final sent = <PrivateEventDetailsUpdateRequest>[];
      var picks = 0;
      final controller = _detailsController(
        pickPhotos: () async {
          picks++;
          return [XFile('photo.jpg')];
        },
        uploadPhotos: (_) => upload.future,
        writeDetails: (request) async {
          sent.add(request);
          throw StateError('Response lost');
        },
      );
      addTearDown(controller.dispose);
      await controller.load();
      final saving = controller.addPhotos();
      expect(controller.uploading, isTrue);
      expect(controller.canEdit, isFalse);
      await controller.addPhotos();
      expect(picks, 1);
      upload.complete((
        uploaded: [
          UploadedPhoto.fromUpload(
            url: 'https://example.com/photo.jpg',
            storagePath: 'events/event-1/media/p1/original.jpg',
            position: 0,
          ),
        ],
        failed: const <XFile>[],
        error: null,
      ));
      await saving;
      expect(controller.pending?.details.eventPhotos, hasLength(1));
      expect(controller.canEdit, isFalse);
      final original = jsonEncode(sent.single.toJson());
      await controller.retryPending();
      expect(sent, hasLength(2));
      expect(jsonEncode(sent.last.toJson()), original);
      expect(picks, 1);
    },
  );

  test(
    'optional media and itinerary survive JSON journal and explicit clearing',
    () {
      final photo = UploadedPhoto.fromUpload(
        url: 'https://example.com/photo.jpg',
        storagePath: 'events/event1/media/photo/original.jpg',
        position: 0,
        now: DateTime(2026),
      );
      final patch = PrivateEventDetailsPatch(
        eventPhotos: [photo],
        itinerary: const [
          EventItineraryItem(
            id: 'stop1',
            kind: EventItineraryKind.stop,
            offsetMinutes: 10,
            title: 'Water stop',
            durationMinutes: 5,
            routeDistanceMeters: 800,
          ),
        ],
      );
      final restored = PrivateEventDetailsPatch.fromJson(
        Map<String, Object?>.from(
          jsonDecode(jsonEncode(patch.toJson())) as Map,
        ),
      );
      expect(restored.eventPhotos, [photo]);
      expect(restored.itinerary, patch.itinerary);
      expect(restored.toJson(), patch.toJson());
      const clear = PrivateEventDetailsPatch(eventPhotos: [], itinerary: []);
      expect(clear.isValid, isTrue);
      expect(clear.toJson(), {'eventPhotos': [], 'itinerary': []});
      final snapshot = PrivateEventDetailsSnapshot.fromResponse({
        'endTimeMillis': null,
        'venueName': null,
        'sourceVenueId': null,
        'eventFormat': null,
        ...patch.toJson(),
      });
      expect(snapshot.eventPhotos, [photo]);
      expect(snapshot.itinerary, patch.itinerary);
    },
  );

  test(
    'partial details preserve inherit, set and clear without implied values',
    () {
      const details = PrivateEventDetailsPatch(
        durationMinutes: EventSetupValue.inherit(),
        venue: EventSetupValue.set('Town Hall'),
        eventFormat: EventSetupValue.clear(),
      );
      expect(details.toJson(), {
        'durationMinutes': {'mode': 'inherit'},
        'venue': {
          'mode': 'set',
          'value': {'name': 'Town Hall'},
        },
        'eventFormat': {'mode': 'clear'},
      });
      expect(
        PrivateEventDetailsPatch.fromJson(details.toJson()).toJson(),
        details.toJson(),
      );
      expect(const PrivateEventDetailsPatch().isValid, isFalse);
      expect(
        const PrivateEventDetailsPatch(
          durationMinutes: EventSetupValue.set(14),
        ).isValid,
        isFalse,
      );
      expect(
        const PrivateEventDetailsPatch(
          durationMinutes: EventSetupValue.set(4321),
        ).isValid,
        isFalse,
      );
      expect(
        const PrivateEventDetailsPatch(
          eventFormat: EventSetupValue.inherit(),
        ).isValid,
        isFalse,
      );
      final format = EventFormatSnapshot.fromActivityKind(ActivityKind.dinner);
      final formatPatch = PrivateEventDetailsPatch(
        eventFormat: EventSetupValue.set(format),
      );
      expect(
        PrivateEventDetailsPatch.fromJson(
          formatPatch.toJson(),
        ).eventFormat!.value!.activityKind,
        ActivityKind.dinner,
      );
    },
  );

  test(
    'map location survives the exact-command journal without invented coordinates',
    () {
      const location = EventMeetingLocation(
        name: 'Town Hall',
        latitude: 19.2,
        longitude: 72.9,
        placeId: 'test-place',
      );
      const patch = PrivateEventDetailsPatch(meetingLocation: location);
      final restored = PrivateEventDetailsPatch.fromJson(patch.toJson());
      expect(restored.meetingLocation, location);
      expect(restored.toJson(), patch.toJson());
      expect(restored.venue, isNull);
      expect(
        const PrivateEventDetailsPatch(
          meetingLocation: location,
          venue: EventSetupValue.clear(),
        ).isValid,
        isFalse,
      );
      expect(
        PrivateEventDetailsPatch(
          meetingLocation: location.copyWith(latitude: double.nan),
        ).isValid,
        isFalse,
      );
      expect(
        () => PrivateEventDetailsPatch.fromJson({
          'venue': {
            'mode': 'set',
            'value': {'name': 'Broken', 'latitude': 19.2},
          },
        }),
        throwsA(anything),
      );
    },
  );

  test(
    'listing terms journal retains exact price and rejects invalid policies',
    () {
      const terms = PrivateEventAdmissionTerms(
        capacityLimit: 12,
        priceInPaise: 50025,
        currency: 'INR',
        cancellationPolicyId: 'strict',
      );
      const patch = PrivateEventDetailsPatch(
        admissionTerms: terms,
        description: 'Shared dinner',
        distanceKm: 5.5,
        pace: 'easy',
      );
      expect(patch.isValid, isTrue);
      final restored = PrivateEventDetailsPatch.fromJson(patch.toJson());
      expect(restored.toJson(), patch.toJson());
      expect(restored.admissionTerms?.priceInPaise, 50025);
      expect(
        const PrivateEventDetailsPatch(
          admissionTerms: PrivateEventAdmissionTerms(
            capacityLimit: 12,
            priceInPaise: 0,
            currency: 'INR',
            cancellationPolicyId: 'strict',
          ),
        ).isValid,
        isFalse,
      );
      expect(
        const PrivateEventDetailsPatch(distanceKm: double.nan).isValid,
        isFalse,
      );
      expect(
        () => PrivateEventAdmissionTerms.fromResponse({
          ...terms.toJson(),
          'unexpected': true,
        }),
        throwsFormatException,
      );
      final snapshot = PrivateEventDetailsSnapshot.fromResponse({
        'endTimeMillis': null,
        'venueName': null,
        'sourceVenueId': null,
        'eventFormat': null,
        'description': 'Shared dinner',
        'admissionTerms': terms.toJson(),
        'distanceKm': 5.5,
        'pace': 'easy',
      });
      expect(snapshot.admissionTerms?.toJson(), terms.toJson());
      expect(snapshot.distanceKm, 5.5);
    },
  );

  test(
    'lost response, revocation and reopen replay one exact journaled command',
    () async {
      final hash = List.filled(64, 'a').join();
      var serverRevision = 2;
      var attempts = 0;
      final sentBodies = <String>[];
      final defaults = ManagerEventSetupDefaults(
        organizerId: 'club-1',
        cityId: 'in-mh-mumbai',
        marketId: 'in-mh-mumbai',
        timezone: 'Asia/Kolkata',
        organizerDefaultsRevision: 1,
        basicsReviewedHash: hash,
        preferencesRevision: 1,
        preferences: const ManagerEventSetupPreferences(
          usualDurationMinutes: 90,
        ),
        preferencesHash: hash,
        reviewedDefaultsHash: hash,
      );
      PrivateEventBasicSummary read() => PrivateEventBasicSummary(
        eventId: 'event-1',
        organizerId: 'club-1',
        setupRevision: serverRevision,
        name: 'Saturday mixer',
        city: const EventSetupCity(
          cityId: 'in-mh-mumbai',
          marketId: 'in-mh-mumbai',
        ),
        localDate: '2026-10-03',
        localStartTime: '19:00',
        timezone: 'Asia/Kolkata',
        startTimeMillis: 1791043800000,
        status: 'active',
        setupDefaults: const {},
        detailsConfigured: serverRevision > 2,
        eventPreferences: null,
        eventDetails: PrivateEventDetailsSnapshot(
          endTimeMillis: serverRevision > 2 ? 1791049200000 : null,
        ),
      );
      Future<PrivateEventCreateReceipt> write(
        PrivateEventDetailsUpdateRequest request,
      ) async {
        sentBodies.add(jsonEncode(request.toJson()));
        attempts++;
        if (attempts == 1) {
          serverRevision = 3;
          throw StateError('Response lost after commit');
        }
        if (attempts == 2) {
          throw StateError('Manager access temporarily revoked');
        }
        return const PrivateEventCreateReceipt(
          eventId: 'event-1',
          setupRevision: 3,
          replayed: true,
        );
      }

      TestPrivateEventDetailsController controller() => createDetailsController(
        userId: 'host-1',
        organizerId: 'club-1',
        eventId: 'event-1',
        readEvent: ({required organizerId, required eventId}) async => read(),
        readDefaults: (_) async => defaults,
        write: write,
      );
      final first = controller();
      await first.load();
      // Existing guests lock basic/format changes, not later venue or duration.
      expect(first.canEdit, isTrue);
      expect(first.canEditFormat, isFalse);
      await first.save(
        const PrivateEventDetailsPatch(eventFormat: EventSetupValue.clear()),
      );
      expect(sentBodies, isEmpty);
      expect(first.pending, isNull);
      expect(first.error, isA<StateError>());
      await first.save(
        const PrivateEventDetailsPatch(
          durationMinutes: EventSetupValue.inherit(),
        ),
      );
      expect(first.pending, isNotNull);
      expect(first.canEdit, isFalse);
      final journal = const PrivateEventDetailsJournal();
      final persisted = await journal.load(
        userId: 'host-1',
        organizerId: 'club-1',
        eventId: 'event-1',
      );
      expect(persisted?.toJson(), first.pending!.toJson());
      first.dispose();

      final reopened = controller();
      await reopened.load();
      expect(reopened.pending?.toJson(), persisted?.toJson());
      await reopened.retryPending();
      expect(reopened.pending, isNotNull);
      expect(reopened.canEdit, isFalse);
      await reopened.retryPending();
      expect(reopened.pending, isNull);
      expect(reopened.event!.setupRevision, 3);
      expect(sentBodies, everyElement(sentBodies.first));
      expect(
        await journal.load(
          userId: 'host-1',
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        isNull,
      );
      reopened.dispose();
    },
  );

  test('failed details reread disables stale editing', () async {
    final hash = List.filled(64, 'a').join();
    var denied = false;
    final controller = createDetailsController(
      userId: 'host-1',
      organizerId: 'club-1',
      eventId: 'event-1',
      readEvent: ({required organizerId, required eventId}) async {
        if (denied) throw StateError('manager access revoked');
        return const PrivateEventBasicSummary(
          eventId: 'event-1',
          organizerId: 'club-1',
          setupRevision: 2,
          name: 'Saturday mixer',
          city: EventSetupCity(
            cityId: 'in-mh-mumbai',
            marketId: 'in-mh-mumbai',
          ),
          localDate: '2026-10-03',
          localStartTime: '19:00',
          timezone: 'Asia/Kolkata',
          startTimeMillis: 1791043800000,
          status: 'active',
          setupDefaults: {},
          detailsConfigured: false,
          eventPreferences: null,
        );
      },
      readDefaults: (_) async => ManagerEventSetupDefaults(
        organizerId: 'club-1',
        cityId: null,
        marketId: null,
        timezone: null,
        organizerDefaultsRevision: null,
        basicsReviewedHash: hash,
        preferencesRevision: 0,
        preferences: const ManagerEventSetupPreferences(),
        preferencesHash: hash,
        reviewedDefaultsHash: hash,
      ),
      write: (_) async => throw StateError('must not write'),
    );
    await controller.load();
    expect(controller.canEdit, isTrue);
    // The listener reports the revoked access; nothing stale stays editable.
    denied = true;
    await controller.eventFeed.refresh();
    await pumpEventQueue();
    expect(controller.event, isNull);
    expect(controller.canEdit, isFalse);
    expect(controller.error, isA<StateError>());
    // Retrying restarts only the failed listener.
    denied = false;
    await controller.load();
    expect(controller.canEdit, isTrue);
    controller.dispose();
  });

  test(
    'wrong-identity reread never unlocks another event after save',
    () async {
      final hash = List.filled(64, 'a').join();
      var saved = false;
      var cancelled = false;
      var currentUid = 'host-1';
      var writes = 0;
      final controller = createDetailsController(
        userId: 'host-1',
        organizerId: 'club-1',
        eventId: 'event-1',
        readEvent: ({required organizerId, required eventId}) async =>
            PrivateEventBasicSummary(
              eventId: saved ? 'other-event' : eventId,
              organizerId: organizerId,
              setupRevision: saved ? 3 : 2,
              name: 'Saturday mixer',
              city: const EventSetupCity(
                cityId: 'in-mh-mumbai',
                marketId: 'in-mh-mumbai',
              ),
              localDate: '2026-10-03',
              localStartTime: '19:00',
              timezone: 'Asia/Kolkata',
              startTimeMillis: 1791043800000,
              status: cancelled ? 'cancelled' : 'active',
              setupDefaults: const {},
              detailsConfigured: false,
              eventPreferences: null,
            ),
        readDefaults: (_) async => ManagerEventSetupDefaults(
          organizerId: 'club-1',
          cityId: null,
          marketId: null,
          timezone: null,
          organizerDefaultsRevision: null,
          basicsReviewedHash: hash,
          preferencesRevision: 0,
          preferences: const ManagerEventSetupPreferences(),
          preferencesHash: hash,
          reviewedDefaultsHash: hash,
        ),
        currentUserId: () => currentUid,
        write: (_) async {
          writes++;
          saved = true;
          return const PrivateEventCreateReceipt(
            eventId: 'event-1',
            setupRevision: 3,
            replayed: false,
          );
        },
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.save(
        const PrivateEventDetailsPatch(venue: EventSetupValue.set('Town Hall')),
      );
      expect(controller.pending, isNull);
      expect(controller.event, isNull);
      expect(controller.canEdit, isFalse);
      expect(controller.error, isA<FormatException>());

      // The server rewrites the view: the event is cancelled.
      saved = false;
      cancelled = true;
      await controller.eventFeed.refresh();
      await pumpEventQueue();
      expect(controller.canEdit, isFalse);
      await controller.save(
        const PrivateEventDetailsPatch(
          venue: EventSetupValue.set('Another venue'),
        ),
      );
      expect(saved, isFalse);
      cancelled = false;
      await controller.eventFeed.refresh();
      await pumpEventQueue();
      expect(controller.canEdit, isTrue);
      currentUid = 'host-2';
      await controller.save(
        const PrivateEventDetailsPatch(
          venue: EventSetupValue.set('Other account venue'),
        ),
      );
      expect(writes, 1);
      expect(controller.canEdit, isFalse);
      controller.invalidateActor();
      currentUid = 'host-1';
      await controller.load();
      expect(controller.event, isNull);
      expect(controller.canEdit, isFalse);
    },
  );

  test(
    'an admission settings save resumes the exact command after restart',
    () async {
      var attempt = 0;
      final bodies = <String>[];
      Future<PrivateEventCreateReceipt> write(
        PrivateEventDetailsUpdateRequest request,
      ) async {
        bodies.add(jsonEncode(request.toJson()));
        attempt++;
        if (attempt == 1) throw StateError('Response lost');
        return const PrivateEventCreateReceipt(
          eventId: 'event-1',
          setupRevision: 3,
          replayed: true,
        );
      }

      final first = _detailsController(writeDetails: write);
      await first.load();
      await first.save(_terms);
      expect(first.pending, isNotNull);
      first.dispose();
      final resumed = _detailsController(writeDetails: write);
      addTearDown(resumed.dispose);
      await resumed.load();
      await resumed.retryPending();
      expect(resumed.pending, isNull);
      expect(bodies, hasLength(2));
      expect(bodies, everyElement(bodies.first));
      expect(
        await const PrivateEventDetailsJournal().load(
          userId: 'host-1',
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        isNull,
      );
    },
  );
}

const _terms = PrivateEventDetailsPatch(
  admissionTerms: PrivateEventAdmissionTerms(
    capacityLimit: 40,
    priceInPaise: 0,
    currency: 'INR',
    cancellationPolicyId: 'notApplicable',
  ),
);
TestPrivateEventDetailsController _detailsController({
  String? Function()? currentUserId,
  WritePrivateEventDetails? writeDetails,
  Future<List<XFile>> Function()? pickPhotos,
  Future<EventPhotoUploads> Function(List<XFile>)? uploadPhotos,
}) {
  final hash = List.filled(64, 'a').join();
  return createDetailsController(
    userId: 'host-1',
    organizerId: 'club-1',
    eventId: 'event-1',
    currentUserId: currentUserId,
    pickPhotos: pickPhotos,
    uploadPhotos: uploadPhotos,
    write: writeDetails ?? (_) async => throw StateError('No details write'),
    readEvent: ({required organizerId, required eventId}) async =>
        const PrivateEventBasicSummary(
          eventId: 'event-1',
          organizerId: 'club-1',
          setupRevision: 2,
          name: 'Synthetic mixer',
          city: EventSetupCity(
            cityId: 'in-mh-mumbai',
            marketId: 'in-mh-mumbai',
          ),
          localDate: '2026-10-03',
          localStartTime: '19:00',
          timezone: 'Asia/Kolkata',
          startTimeMillis: 1791043800000,
          status: 'active',
          setupDefaults: {},
          detailsConfigured: false,
          eventPreferences: null,
        ),
    readDefaults: (_) async => ManagerEventSetupDefaults(
      organizerId: 'club-1',
      cityId: null,
      marketId: null,
      timezone: null,
      organizerDefaultsRevision: null,
      basicsReviewedHash: hash,
      preferencesRevision: 0,
      preferences: const ManagerEventSetupPreferences(),
      preferencesHash: hash,
      reviewedDefaultsHash: hash,
    ),
  );
}
