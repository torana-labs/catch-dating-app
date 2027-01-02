import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_publication_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/create/create_controller.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_host_app/create/event_publication_controller.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_media_service.dart';
import 'package:catch_host_app/create/private_event_preferences_controller.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/event_controller_test_support.dart';

final _hash = 'a' * 64;

final _defaults = ManagerEventSetupDefaults(
  organizerId: 'club-1',
  cityId: 'in-mh-mumbai',
  marketId: 'in-mh-mumbai',
  timezone: 'Asia/Kolkata',
  organizerDefaultsRevision: 1,
  basicsReviewedHash: _hash,
  preferencesRevision: 1,
  preferences: const ManagerEventSetupPreferences(),
  preferencesHash: _hash,
  reviewedDefaultsHash: _hash,
);

/// What one call to the server does.
enum _Answer {
  /// Applied, and the app hears so.
  saved,

  /// Never arrived.
  offline,

  /// Applied, but the answer was lost on the way back.
  answerLost,

  /// The server turned the request down.
  refused,
}

/// The server side of the setup commands: one event, its receipts, and what
/// happens to the next calls.
class _Server {
  int revision = 2;
  String name = 'Tuesday Trivia Night';
  String visibility = 'private';

  /// What the server says publishing still needs.
  List<String> missing = const [];

  /// The app's listeners hear of a commit even when its answer is lost.
  void Function() onCommit = () {};
  final next = <_Answer>[];
  final sent = <String>[];
  final _receipts = <String, int>{};

  /// Why the event can't be read, if it can't.
  Object? readFailure;

  PrivateEventBasicSummary read() =>
      readFailure == null ? event : throw readFailure!;

  PrivateEventBasicSummary get event => PrivateEventBasicSummary(
    eventId: 'event-1',
    organizerId: 'club-1',
    setupRevision: revision,
    name: name,
    city: const EventSetupCity(
      cityId: 'in-mh-mumbai',
      marketId: 'in-mh-mumbai',
    ),
    localDate: '2026-12-01',
    localStartTime: '19:30',
    timezone: 'Asia/Kolkata',
    startTimeMillis: 1796139000000,
    status: 'active',
    setupDefaults: const <String, Object?>{},
    detailsConfigured: false,
    eventPreferences: null,
    canEditBasics: true,
    publicationState: visibility,
    publicationReadiness: EventPublicationReadiness(
      canPublish: visibility == 'private' && missing.isEmpty,
      missing: missing,
    ),
  );

  ({int revision, bool replayed}) run(
    String command,
    String requestId, [
    void Function()? apply,
  ]) {
    sent.add('$command $requestId');
    final answer = next.isEmpty ? _Answer.saved : next.removeAt(0);
    if (answer == _Answer.offline) throw StateError('offline');
    final earlier = _receipts[requestId];
    if (earlier != null) return (revision: earlier, replayed: true);
    if (answer == _Answer.refused) {
      throw FirebaseFunctionsException(
        code: 'failed-precondition',
        message: 'Choose a venue first.',
      );
    }
    apply?.call();
    _receipts[requestId] = ++revision;
    onCommit();
    if (answer == _Answer.answerLost) throw StateError('connection lost');
    return (revision: revision, replayed: false);
  }

  PrivateEventCreateReceipt receipt(({int revision, bool replayed}) result) =>
      PrivateEventCreateReceipt(
        eventId: 'event-1',
        setupRevision: result.revision,
        replayed: result.replayed,
      );
}

class _Commands extends CreateEventDraftController {
  _Commands(this.server, this.kept);
  final _Server server;

  /// The phone's copy of the event's draft.
  final EventDraft? kept;

  @override
  Future<EventDraft?> draftOfEvent({
    required String organizerId,
    required String eventId,
  }) async => kept;

  @override
  Future<EventDraft?> saveDraft(EventDraft draft) async => draft;

  @override
  Future<void> deleteDraft({
    required String organizerId,
    required String draftId,
  }) async {}

  @override
  Future<PrivateEventCreateReceipt> createPrivateEvent({
    required String organizerId,
    required String requestId,
    required PrivateEventBasics basics,
  }) async => server.receipt(
    server.run('create', requestId, () => server.name = basics.name),
  );

  @override
  Future<PrivateEventCreateReceipt> updatePrivateEventBasics(
    PrivateEventBasicsUpdateRequest request,
  ) async {
    final result = server.run(
      'basics',
      request.requestId,
      () => server.name = request.basics.name,
    );
    return server.receipt(result);
  }
}

class _NoDefaults extends HostEventSetupDefaultViewReads {
  _NoDefaults() : super(FakeFirebaseFirestore());

  @override
  Stream<ManagerEventSetupDefaultsView> watch(String organizerId) =>
      Stream.error(StateError('no defaults view'));
}

/// The phone's photo picker: two photos each time.
class _Gallery extends Fake implements ImageUploadRepository {
  @override
  Future<List<XFile>> pickImages({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
    int? limit,
  }) async => [
    for (final name in ['room.jpg', 'table.jpg'])
      XFile.fromData(Uint8List(1), name: name, path: name),
  ];
}

void main() {
  late _Server server;
  late int photoFailures;
  late Object photoFailure;
  late List<String> uploads;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = _Server();
    photoFailures = 0;
    photoFailure = StateError('upload failed');
    uploads = [];
  });

  /// Opens the flow as the app does after a start or a restart: the setup
  /// controllers are the real ones, over the phone's stored requests.
  /// [fromEvents] opens the saved event from the list, with [kept] as the
  /// phone's copy of it.
  ({CreateController flow, CreateFlowState Function() state}) open({
    bool created = true,
    CreateStep? step = CreateStep.basics,
    EventDraft Function(EventDraft draft)? change,
    bool fromEvents = false,
    EventDraft? kept,
  }) {
    final events = setupViewFeed(
      ({required organizerId, required eventId}) async => server.read(),
      organizerId: 'club-1',
      eventId: 'event-1',
    );
    server.onCommit = events.refresh;
    final defaults = defaultsViewFeed((_) async => _defaults, 'club-1');
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        createEventDraftControllerProvider.overrideWith(
          () => _Commands(server, kept),
        ),
        watchPrivateEventPolicyProvider(
          'event-1',
        ).overrideWith((ref) => Stream.value(null)),
        hostEventSetupDefaultViewReadsProvider.overrideWithValue(_NoDefaults()),
        privateEventSetupViewProvider(
          organizerId: 'club-1',
          eventId: 'event-1',
        ).overrideWith((ref) => events.stream),
        managerEventSetupDefaultsViewProvider(
          'club-1',
        ).overrideWith((ref) => defaults.stream),
        privateEventDetailsDependenciesProvider.overrideWithValue(
          PrivateEventDetailsDependencies(
            write: refreshingAfter(
              (request) async =>
                  server.receipt(server.run('details', request.requestId)),
              [events],
            ),
            pickPhotos: (_) async => [XFile('photo.jpg')],
            uploadPhotos: (_, photos) async {
              if (photoFailures-- <= 0) {
                uploads.addAll([for (final photo in photos) photo.name]);
                return (
                  uploaded: const <UploadedPhoto>[],
                  failed: const <XFile>[],
                  error: null,
                );
              }
              return (
                uploaded: const <UploadedPhoto>[],
                failed: photos,
                error: photoFailure,
              );
            },
          ),
        ),
        privateEventMediaServiceProvider.overrideWithValue(
          PrivateEventMediaService(
            images: _Gallery(),
            currentUserId: () => 'host-1',
          ),
        ),
        privateEventPreferencesDependenciesProvider.overrideWithValue(
          PrivateEventPreferencesDependencies(
            write: refreshingAfter(
              (request) async =>
                  server.receipt(server.run('preferences', request.requestId)),
              [events],
            ),
          ),
        ),
        eventPublicationDependenciesProvider.overrideWithValue(
          EventPublicationDependencies(
            write: refreshingAfter((request) async {
              final result = server.run(
                'publish',
                request.requestId,
                () => server.visibility = 'published',
              );
              return EventPublicationReceipt(
                eventId: 'event-1',
                setupRevision: result.revision,
                publicationState: 'published',
                replayed: result.replayed,
              );
            }, [events]),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final args = CreateFlowArgs(
      organizer: buildOrganizer(
        locationCityId: 'in-mh-mumbai',
        locationMarketId: 'in-mh-mumbai',
      ),
      userId: 'host-1',
      now: DateTime(2026, 11, 27),
      initialSavedEventId: fromEvents ? 'event-1' : null,
      initialDraft: fromEvents
          ? null
          : (change ?? (draft) => draft)(
              EventDraft(
                id: 'draft-1',
                organizerId: 'club-1',
                savedAt: DateTime(2026, 11, 27),
                name: 'Tuesday Trivia Night',
                activityKind: 'pubQuiz',
                eventLocalDate: '2026-12-01',
                eventLocalStartTime: '19:30',
                meetingPoint: 'Harbour Room',
                startingPointLat: 19.0596,
                startingPointLng: 72.8295,
                price: '499',
                capacity: '24',
                eventCreateReceiptEventId: created ? 'event-1' : null,
              ),
            ),
    );
    final provider = createControllerProvider(args);
    container.listen(provider, (_, _) {});
    final flow = container.read(provider.notifier);
    if (!fromEvents && step != null) flow.goTo(step);
    return (flow: flow, state: () => container.read(provider));
  }

  /// A step that hangs would fail here rather than at the suite's timeout.
  Future<void> press(CreateController flow) =>
      flow.next().timeout(const Duration(seconds: 5));

  for (final lost in [_Answer.offline, _Answer.answerLost]) {
    test('Next sends a save again after ${lost.name}', () async {
      final app = open();
      await flushTestEventQueue();
      server.next.add(lost);
      await press(app.flow);
      expect(app.state().error, isA<StateError>());
      expect(app.state().step, CreateStep.basics);

      await press(app.flow);
      expect(app.state().error, isNull);
      expect(app.state().step, CreateStep.when);
      // The same request first, then what the form holds now.
      expect(server.sent, hasLength(3));
      expect(server.sent[1], server.sent[0]);
      expect(server.sent[2], isNot(server.sent[0]));
    });
  }

  test('a request the server refused is not sent again', () async {
    final app = open();
    await flushTestEventQueue();
    server.next.add(_Answer.refused);
    await press(app.flow);
    expect(app.state().error, isA<FirebaseFunctionsException>());

    await press(app.flow);
    expect(app.state().step, CreateStep.when);
    expect(server.sent, hasLength(2));
    expect(server.sent[1], isNot(server.sent[0]));
  });

  test('a waiting save goes out after the app was closed', () async {
    final before = open();
    await flushTestEventQueue();
    server.next.add(_Answer.offline);
    await press(before.flow);

    final after = open();
    await flushTestEventQueue();
    await press(after.flow);
    expect(after.state().step, CreateStep.when);
    expect(server.sent[1], server.sent[0]);
  });

  test('Next sends the ticket preferences again', () async {
    final app = open(step: CreateStep.tickets);
    await flushTestEventQueue();
    server.next.addAll([_Answer.saved, _Answer.answerLost]);
    await press(app.flow);
    expect(app.state().step, CreateStep.tickets);

    await press(app.flow);
    expect(app.state().step, CreateStep.plan);
    final preferences = server.sent.where((s) => s.startsWith('preferences'));
    expect(preferences.elementAt(1), preferences.first);
  });

  for (final lost in [_Answer.offline, _Answer.answerLost]) {
    test('Publish finishes on the next try after ${lost.name}', () async {
      final app = open(step: CreateStep.plan);
      await flushTestEventQueue();
      // The When and Tickets steps, the preferences and the plan go first.
      server.next.addAll([for (var i = 0; i < 4; i += 1) _Answer.saved, lost]);
      await press(app.flow);
      expect(app.state().step, CreateStep.plan);

      await press(app.flow);
      expect(app.state().step, CreateStep.share);
      expect(server.visibility, 'published');
      final publishes = server.sent.where((s) => s.startsWith('publish'));
      expect(publishes.toSet(), hasLength(1));
    });
  }

  test('a draft with nothing left publishes from its own page', () async {
    final app = open(step: null);
    await flushTestEventQueue();
    expect(app.state().showsWhatsLeft, isTrue);
    await press(app.flow);
    expect(app.state().step, CreateStep.share);
    expect(server.visibility, 'published');
  });

  test('Publish saves the steps the step list moved past', () async {
    final app = open(created: false, step: CreateStep.plan);
    await flushTestEventQueue();
    await press(app.flow);
    expect(app.state().step, CreateStep.share);
    expect(
      [for (final command in server.sent) command.split(' ').first],
      ['create', 'details', 'details', 'preferences', 'details', 'publish'],
    );
  });

  for (final (reason, change, step, problems) in [
    (
      'a place',
      (EventDraft draft) => draft.copyWith(meetingPoint: null),
      CreateStep.when,
      {CreateProblem.place},
    ),
    (
      'how far and how fast a run goes',
      (EventDraft draft) => draft.copyWith(activityKind: 'socialRun'),
      CreateStep.basics,
      {CreateProblem.distance, CreateProblem.pace},
    ),
    (
      'a whole booking link',
      (EventDraft draft) => draft.copyWith(
        externalBookingMode: true,
        externalEventUrl: 'tickets.example.com',
      ),
      CreateStep.tickets,
      {CreateProblem.bookingLink},
    ),
  ]) {
    test('Publish without $reason opens its step and sends nothing', () async {
      final app = open(step: CreateStep.plan, change: change);
      await flushTestEventQueue();
      await press(app.flow);
      expect(app.state().step, step);
      expect(app.state().problems, problems);
      expect(app.state().working, isFalse);
      expect(server.sent, isEmpty);
    });
  }

  test('Publish says so when the page is not visible yet', () async {
    server.missing = ['organizerVisibility'];
    final app = open(step: CreateStep.plan);
    await flushTestEventQueue();
    app.flow.setRepeatWeekly(true);
    await press(app.flow);
    expect(app.state().step, CreateStep.plan);
    expect(app.state().publishRefused, isTrue);
    expect(app.state().error, isNull);
    expect(app.state().seriesEventIds, isEmpty);
    expect(server.visibility, 'private');
  });

  test('selling elsewhere without a whole link stays on Tickets', () async {
    final app = open(
      step: CreateStep.tickets,
      change: (draft) => draft.copyWith(externalBookingMode: true),
    );
    await flushTestEventQueue();
    await press(app.flow);
    expect(app.state().step, CreateStep.tickets);
    expect(app.state().problems, {CreateProblem.bookingLink});

    app.flow.edit(
      (draft) => draft.copyWith(externalEventUrl: 'https://example.com/night'),
    );
    await press(app.flow);
    expect(app.state().step, CreateStep.plan);
  });

  test('photos picked first wait, then follow the event', () async {
    final app = open(created: false);
    await flushTestEventQueue();
    await app.flow.addPhotos();
    expect(app.state().error, isNull);
    expect(app.state().pickedPhotos, hasLength(2));
    await app.flow.changePhoto(
      app.state().pickedPhotos.last.id,
      EventPhotoAction.cover,
    );

    await press(app.flow);
    expect(app.state().step, CreateStep.when);
    expect(uploads, isEmpty);

    await press(app.flow);
    await flushTestEventQueue();
    expect(app.state().step, CreateStep.tickets);
    expect(uploads, ['table.jpg', 'room.jpg']);
    expect(app.state().pickedPhotos, isEmpty);
    expect(app.state().photosNotAdded, 0);
  });

  test('picked photos that fail to upload wait for Retry', () async {
    final app = open(created: false, step: CreateStep.when);
    await flushTestEventQueue();
    photoFailures = 1;
    await app.flow.addPhotos();
    await press(app.flow);
    await flushTestEventQueue();
    expect(app.state().photosNotAdded, 2);

    await app.flow.retryPhotos();
    expect(uploads, ['room.jpg', 'table.jpg']);
    expect(app.state().photosNotAdded, 0);
  });

  test('why a photo was refused stays until photos are sent again', () async {
    final app = open();
    await flushTestEventQueue();
    photoFailures = 1;
    photoFailure = FirebaseFunctionsException(
      code: 'failed-precondition',
      message: 'This photo is too large.',
    );
    await app.flow.addPhotos();
    await press(app.flow);
    app.flow.edit((draft) => draft.copyWith(name: 'Wednesday Trivia'));
    expect(app.state().step, CreateStep.when);
    expect(app.state().photoError, photoFailure);

    await app.flow.retryPhotos();
    expect(app.state().photoError, isNull);
  });

  test('a failed photo says so and does not hold up Next', () async {
    final app = open();
    await flushTestEventQueue();
    photoFailures = 1;
    await app.flow.addPhotos();
    // The line under the photos says it, with Retry; a banner would repeat it.
    expect(app.state().photosNotAdded, 1);
    expect(app.state().error, isNull);

    await press(app.flow);
    expect(app.state().step, CreateStep.when);
  });

  group('an event opened from the list', () {
    EventDraft copy({
      List<String> unsent = const ['tickets'],
      int revision = 2,
    }) => EventDraft(
      id: 'draft-1',
      organizerId: 'club-1',
      savedAt: DateTime(2026, 11, 26),
      name: 'Name typed long ago',
      price: '499',
      capacity: '24',
      waitlistEnabled: false,
      unsentSteps: unsent,
      eventCreateReceiptEventId: 'event-1',
      eventCreateReceiptRevision: revision,
    );

    test('puts back only what was typed and never sent', () async {
      final app = open(fromEvents: true, kept: copy());
      await flushTestEventQueue();
      expect(app.state().showsWhatsLeft, isTrue);
      expect(app.state().draft.name, 'Tuesday Trivia Night');
      expect(app.state().draft.price, '499');
      expect(app.state().draft.capacity, '24');
      expect(app.state().waitlist, isFalse);
      expect(app.state().changedSince, isFalse);
    });

    test('says it did not load, and opens on the next try', () async {
      server.readFailure = StateError('offline');
      final app = open(fromEvents: true, kept: copy());
      await flushTestEventQueue();
      expect(app.state().savedError, server.readFailure);

      server.readFailure = null;
      app.flow.retrySaved();
      await flushTestEventQueue();
      expect(app.state().savedError, isNull);
      expect(app.state().draft.name, 'Tuesday Trivia Night');
      expect(app.state().draft.price, '499');
    });

    test('says when the event changed after that', () async {
      final app = open(fromEvents: true, kept: copy(revision: 1));
      await flushTestEventQueue();
      expect(app.state().changedSince, isTrue);
    });

    test('is the event as saved when everything was sent', () async {
      final app = open(
        fromEvents: true,
        kept: copy(unsent: const [], revision: 1),
      );
      await flushTestEventQueue();
      expect(app.state().draft.price, isNull);
      expect(app.state().waitlist, isTrue);
      expect(app.state().changedSince, isFalse);
      // The saved event has no format yet.
      expect(app.state().step, CreateStep.basics);
    });
  });

  test('a change made after a failed first save is not lost', () async {
    final app = open(created: false, step: CreateStep.when);
    await flushTestEventQueue();
    server.next.add(_Answer.answerLost);
    await press(app.flow);
    app.flow.edit((draft) => draft.copyWith(name: 'Wednesday Trivia Night'));

    await press(app.flow);
    expect(app.state().step, CreateStep.tickets);
    expect(server.name, 'Wednesday Trivia Night');
    final creates = server.sent.where((s) => s.startsWith('create'));
    expect(creates.toSet(), hasLength(1));
  });
}
