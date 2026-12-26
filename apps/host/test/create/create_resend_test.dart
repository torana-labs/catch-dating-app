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
import 'package:catch_host_app/create/event_publication_controller.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_preferences_controller.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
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

  /// The app's listeners hear of a commit even when its answer is lost.
  void Function() onCommit = () {};
  final next = <_Answer>[];
  final sent = <String>[];
  final _receipts = <String, int>{};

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
      canPublish: visibility == 'private',
      missing: const [],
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
  _Commands(this.server);
  final _Server server;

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

void main() {
  late _Server server;
  late int photoFailures;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = _Server();
    photoFailures = 0;
  });

  /// Opens the flow as the app does after a start or a restart: the setup
  /// controllers are the real ones, over the phone's stored requests.
  ({CreateController flow, CreateFlowState Function() state}) open({
    bool created = true,
    CreateStep step = CreateStep.basics,
  }) {
    final events = setupViewFeed(
      ({required organizerId, required eventId}) async => server.event,
      organizerId: 'club-1',
      eventId: 'event-1',
    );
    server.onCommit = events.refresh;
    final defaults = defaultsViewFeed((_) async => _defaults, 'club-1');
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        createEventDraftControllerProvider.overrideWith(
          () => _Commands(server),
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
                return (
                  uploaded: const <UploadedPhoto>[],
                  failed: const <XFile>[],
                  error: null,
                );
              }
              return (
                uploaded: const <UploadedPhoto>[],
                failed: photos,
                error: StateError('upload failed'),
              );
            },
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
      initialDraft: EventDraft(
        id: 'draft-1',
        organizerId: 'club-1',
        savedAt: DateTime(2026, 11, 27),
        name: 'Tuesday Trivia Night',
        activityKind: 'pubQuiz',
        eventLocalDate: '2026-12-01',
        eventLocalStartTime: '19:30',
        price: '499',
        capacity: '24',
        eventCreateReceiptEventId: created ? 'event-1' : null,
      ),
    );
    final provider = createControllerProvider(args);
    container.listen(provider, (_, _) {});
    final flow = container.read(provider.notifier)..goTo(step);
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
      server.next.addAll([_Answer.saved, lost]);
      await press(app.flow);
      expect(app.state().step, CreateStep.plan);

      await press(app.flow);
      expect(app.state().step, CreateStep.share);
      expect(server.visibility, 'published');
      final publishes = server.sent.where((s) => s.startsWith('publish'));
      expect(publishes.toSet(), hasLength(1));
    });
  }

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
