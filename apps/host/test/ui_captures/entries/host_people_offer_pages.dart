// People's pages with no tab of their own: a new saved group and possible
// duplicates, and the offer pages an answer opens onto. Each capture draws the
// route's own screen.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_preferences_repository.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_forms/data/event_offer_configuration_reads.dart';
import 'package:catch_forms/data/event_offer_preferences_journal.dart';
import 'package:catch_forms/data/event_offer_preferences_repository.dart';
import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_response_query.dart';
import 'package:catch_host_app/forms/event_offer_preferences_controller.dart';
import 'package:catch_host_app/forms/host_form_response_query_controller.dart';
import 'package:catch_host_app/forms/host_response_review_detail.dart';
import 'package:catch_host_app/forms/offer_screen.dart';
import 'package:catch_host_app/forms/offer_settings_screen.dart';
import 'package:catch_host_app/forms/response_screen.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_host_app/people/saved_group_screen.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/event_setup_views.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/hosts/people/people_captures.dart';
import '../../support/hosts/people/people_fixtures.dart';

final _organizerId = HostOperationsFixtures.primaryOrganizer.id;
const _uid = 'capture-manager';
const _eventId = 'long-monsoon-trivia';

List<Object> _account() => [
  ...hostShellCaptureOverrides(_uid),
  uidProvider.overrideWithValue(const AsyncData<String?>(_uid)),
  watchOrganizerProvider(_organizerId).overrideWithValue(
    AsyncData<Organizer?>(HostOperationsFixtures.primaryOrganizer),
  ),
];

// ---- A new saved group ----------------------------------------------------

List<Object> _newGroup(HostSavedGroupState state) => [
  ...hostPeopleCaptureOverrides(),
  hostSavedGroupControllerProvider(
    peopleOrganizer.id,
    null,
  ).overrideWithValue(state),
];

// ---- Possible duplicates --------------------------------------------------

HostContactMergeCandidate _pair(
  int index,
  String first,
  String second, {
  bool sameEmail = false,
}) => HostContactMergeCandidate.fromMap({
  'candidateId': 'pair-$index',
  'contacts': [
    {
      'contactId': 'pair-$index-a',
      'displayName': first,
      'phoneE164': '+9198200000${10 + index}',
      'email': 'guest$index@example.com',
      'linkedAccount': true,
      'primarySource': 'catchBooking',
      'revision': 3,
    },
    {
      'contactId': 'pair-$index-b',
      'displayName': second,
      'phoneE164': sameEmail ? null : '+9198200000${10 + index}',
      'email': sameEmail ? 'guest$index@example.com' : null,
      'linkedAccount': false,
      'primarySource': 'hostImport',
      'revision': 1,
    },
  ],
  'matchKinds': [sameEmail ? 'sameEmail' : 'sameVerifiedPhone'],
  'confidence': 'verified',
  'sourceKinds': ['catchBooking', 'hostImport'],
  'sharedEventIds': ['e1', 'e2'],
  'sharedEventCount': 2 + index,
  'updatedAtMillis': 1790000000000,
  'decisionState': 'none',
  'decisionRevision': null,
  'canReopen': false,
});

final _pairs = [
  _pair(
    0,
    'Lakshmi Venkataraman Subramaniam',
    'Lakshmi V. Subramaniam (table six)',
  ),
  _pair(1, 'Ishaan Mehta', 'Ishaan M', sameEmail: true),
  _pair(2, 'Rhea Kapoor', 'Rhea K'),
  _pair(3, 'Kabir Rao', 'Kabir R', sameEmail: true),
  _pair(4, 'Meera Iyer', 'Meera I'),
];

List<Object> _duplicates(HostDuplicatesState state) => [
  ...hostShellCaptureOverrides(_uid),
  for (final view in HostDuplicatesView.values)
    hostDuplicatesControllerProvider(
      _organizerId,
      view,
    ).overrideWithValue(state),
];

// ---- An answer opened from an offer ---------------------------------------

HostFormResponseAnswer _answer(String id, String label, String answer) =>
    HostFormResponseAnswer(
      questionId: id,
      key: id,
      label: label,
      kind: 'longText',
      privacyClass: 'organizer',
      hostPresentation: 'answer',
      answer: answer,
      origin: HostFormDataOrigin.respondentGranted,
      assetDownloads: const [],
    );

HostResponseReviewDetail _review({required bool inPeople}) =>
    HostResponseReviewDetail(
      response: HostFormResponseDetail(
        contactId: inPeople ? 'contact-one' : null,
        applicationId: 'application-one',
        response: HostFormResponseSummary(
          responseId: 'response-one',
          formId: 'form',
          formTitle: 'The Long Monsoon Trivia Championship: ask for a table',
          versionId: 'form_v1',
          version: 1,
          status: HostFormResponseStatus.submitted,
          identityKind: HostFormResponseIdentityKind.phoneVerified,
          identity: const HostFormResponseIdentity(
            displayName: 'Lakshmi Venkataraman Subramaniam',
            email: 'lakshmi@example.com',
            phoneE164: '+919820000000',
            origin: HostFormDataOrigin.respondentGranted,
          ),
          sourceLinkId: null,
          sourceLabel: null,
          submittedAt: DateTime(2026, 9, 23, 18),
          withdrawnAt: null,
          highlights: const [],
          conversionKinds: const {},
        ),
        answers: [
          _answer(
            'why',
            'What brings you to this one?',
            'We have played the Tuesday quiz since the first season and want '
                'to bring four friends who have never been. Two of them know '
                'far too much about cricket.',
          ),
          _answer('table', 'Who is on your team?', 'Dev, Rhea, Sameer, Zoya'),
          _answer('food', 'Anything you cannot eat?', 'No peanuts, please'),
          _answer('before', 'Have you been before?', 'Yes, eleven times'),
          _answer('arrive', 'When will you arrive?', 'About 7:15 PM'),
        ],
        consentVersion: 'v1',
        completionMillis: 184000,
      ),
      application: HostApplicationDetail(
        organizerId: _organizerId,
        applicationId: 'application-one',
        formId: 'form',
        formVersionId: 'form_v1',
        targetKind: 'organizer',
        targetId: _organizerId,
        applicantDisplayName: 'Lakshmi Venkataraman Subramaniam',
        reviewStatus: HostApplicationReviewStatus.approved,
        answers: const [],
        outreach: const HostApplicationOutreach(
          phoneE164: '+919820000000',
          email: 'lakshmi@example.com',
          instagramUrl: null,
          linkedinUrl: null,
        ),
        reviewNote: 'Seat near the stage; one of the team uses a wheelchair.',
        assignedReviewerUid: null,
        submittedAt: DateTime(2026, 9, 23, 18),
        reviewedAt: DateTime(2026, 9, 24, 9),
        revision: 2,
        contactId: inPeople ? 'contact-one' : null,
        sourceResponseId: 'response-one',
        dataAccessState: 'submittedFormResponse',
      ),
    );

List<Object> _offerReview(AsyncValue<HostResponseReviewDetail> detail) => [
  ..._account(),
  hostResponseReviewDetailProvider((
    organizerId: _organizerId,
    responseId: 'response-one',
    applicationId: null,
  )).overrideWithValue(detail),
];

HostResponseScreen _offerReviewScreen() => HostResponseScreen(
  organizerId: _organizerId,
  responseId: 'response-one',
  returnToOffer: true,
);

// ---- Offer payment settings -----------------------------------------------

/// No unfinished save waits on this phone.
class _EmptyOfferJournal extends EventOfferPreferencesJournal {
  const _EmptyOfferJournal();

  @override
  Future<EventOfferPreferencesUpdateRequest?> load({
    required String userId,
    required String organizerId,
    required String eventId,
  }) async => null;
}

final _hash = List.filled(64, 'a').join();

final _offerDefaults = ManagerEventSetupDefaults(
  organizerId: _organizerId,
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

EventOfferConfiguration _offerConfiguration({required bool set}) =>
    EventOfferConfiguration(
      organizerId: _organizerId,
      eventId: _eventId,
      eventSourceRevision: 8,
      startsAtMillis: DateTime(2026, 10, 27, 19, 30).millisecondsSinceEpoch,
      nowMillis: DateTime(2026, 10, 20, 9).millisecondsSinceEpoch,
      suggestedExpiresAtMillis: DateTime(
        2026,
        10,
        21,
        9,
      ).millisecondsSinceEpoch,
      preferencesRevision: set ? 3 : 0,
      preferences: !set
          ? null
          : const PrivateEventPreferencesSnapshot(
              revision: 3,
              intents: PrivateEventPreferenceIntents(),
              resolvedValues: {
                'expectedAmountMinor': 1249900,
                'currency': 'INR',
                'collectionPreference': 'reusablePage',
                'paymentLink': {
                  'enabled': true,
                  'url': 'https://pay.example.com/long-monsoon-trivia',
                },
                'offerValidityMinutes': 1440,
                'offerMessageTemplate':
                    'Your table is held for a day. Pay on the page, then '
                    'reply here with the names of everyone in your team.',
              },
              paymentTerms: {},
            ),
    );

/// [configuration] as saved, a read that fails with [error], or neither: a
/// read still waiting.
List<Object> _offerSettings({
  EventOfferConfiguration? configuration,
  Object? error,
}) => [
  ..._account(),
  eventOfferPreferencesDependenciesProvider.overrideWithValue(
    EventOfferPreferencesDependencies(
      write: (_) => throw UnimplementedError(),
      currentUserId: () => _uid,
      journal: const _EmptyOfferJournal(),
    ),
  ),
  eventOfferConfigurationProvider(
    organizerId: _organizerId,
    eventId: _eventId,
  ).overrideWith(
    (ref) => configuration != null
        ? Stream.value(configuration)
        : error != null
        ? Stream.error(error)
        : Completer<EventOfferConfiguration>().future.asStream(),
  ),
  managerEventSetupDefaultsViewProvider(
    _organizerId,
  ).overrideWithValue(AsyncData(managerDefaultsViewOf(_offerDefaults))),
];

HostOfferSettingsScreen _offerSettingsScreen() => HostOfferSettingsScreen(
  organizerId: _organizerId,
  eventId: _eventId,
  onBack: () {},
);

// ---- Offering several people at once --------------------------------------

/// Answers one query with twelve chosen responses.
class _ChosenAnswers implements HostResponseQueryGateway {
  const _ChosenAnswers();

  @override
  Future<HostResponseQueryPage> query(HostResponseQueryRequest request) async {
    final ids = [for (var i = 0; i < 12; i++) 'response-$i'];
    return HostResponseQueryPage(
      form: const HostResponseQueryForm(
        formId: 'form',
        title: 'Ask for a table',
        versionId: 'form_v1',
        version: 1,
      ),
      items: [
        for (final id in ids)
          HostResponseQueryRow.fromMap({
            'responseId': id,
            'formId': 'form',
            'formTitle': 'Ask for a table',
            'versionId': 'form_v1',
            'version': 1,
            'status': 'submitted',
            'identityKind': 'phoneVerified',
            'identity': {
              'displayName': 'Guest $id',
              'email': null,
              'phoneE164': null,
              'origin': 'respondentGranted',
            },
            'sourceLinkId': null,
            'submittedAtMillis': 1790000000000,
            'withdrawnAtMillis': null,
          }),
      ],
      nextCursor: null,
      total: ids.length,
      selectedIds: ids.toSet(),
      queryHash: 'query',
      resultHash: 'result',
      fieldCatalog: const [],
    );
  }
}

/// The offer opened on twelve chosen answers. In the app the answers are
/// chosen before the offer opens, and the page reads its events only then, so
/// this waits for the selection first.
class _OfferToChosenAnswers extends StatefulWidget {
  const _OfferToChosenAnswers();

  @override
  State<_OfferToChosenAnswers> createState() => _OfferToChosenAnswersState();
}

class _OfferToChosenAnswersState extends State<_OfferToChosenAnswers> {
  final _query = HostResponseQueryController(const _ChosenAnswers());
  late final Future<void> _chosen = _chooseAll();

  Future<void> _chooseAll() async {
    await _query.apply(
      HostResponseQueryRequest(
        organizerId: _organizerId,
        formId: 'form',
        versionId: 'form_v1',
      ),
    );
    _query.view.availableIds.forEach(_query.toggleSelection);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _chosen,
    builder: (context, chosen) => chosen.connectionState == ConnectionState.done
        ? HostOfferScreen.query(
            organizerId: _organizerId,
            formId: 'form',
            query: _query,
          )
        : const SizedBox.shrink(),
  );
}

/// The offer reads events and offers from Firestore and must call no
/// function to draw its first page.
class _NoCallables extends Fake implements FirebaseFunctions {
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      throw StateError('Unexpected callable: $name');
}

enum _EventsRead { some, none, waiting, failed }

/// The organizer's coming events, far enough ahead to stay offerable. The
/// first page chooses none, so no event's payment setup is read.
class _OfferEvents extends Fake implements HostOfferEventTargetsGateway {
  _OfferEvents(this.read);

  final _EventsRead read;

  @override
  Future<HostOfferEventTargetPage> list({
    required String organizerId,
    String? cursor,
  }) => switch (read) {
    _EventsRead.waiting => Completer<HostOfferEventTargetPage>().future,
    _EventsRead.failed => Future.error(StateError('Events could not load')),
    _EventsRead.none => Future.value(const HostOfferEventTargetPage([], null)),
    _EventsRead.some => Future.value(_page()),
  };

  HostOfferEventTargetPage _page() => HostOfferEventTargetPage([
    for (final (index, name) in const [
      'The Long Monsoon Trivia Championship and Late Supper',
      'Salt Air Social Run',
      'Long Table Supper',
      'Clay and Coffee',
      'Sunday run and breakfast',
      'Harbor Lights Walk',
    ].indexed)
      HostOfferEventTarget(
        eventId: 'event-$index',
        name: name,
        startTime: DateTime.utc(2036, 7, 18 + index * 3, 14),
        timezone: 'Asia/Kolkata',
        publicationState: 'private',
        setupRevision: 1,
      ),
  ], null);
}

List<Object> _offerTo([_EventsRead events = _EventsRead.some]) => [
  ..._account(),
  firebaseAuthProvider.overrideWithValue(
    MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: _uid)),
  ),
  firebaseFunctionsProvider.overrideWithValue(_NoCallables()),
  firebaseFirestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
  hostOfferEventTargetsGatewayProvider.overrideWithValue(_OfferEvents(events)),
  commandJournalStorageProvider.overrideWithValue(
    () async => MemoryCommandJournalStorage(),
  ),
];

Future<void> _waitForOfferEvents(WidgetTester tester) async {
  await _settleOffer(tester);
  await pumpUntilFound(
    tester,
    find.byKey(const ValueKey<String>('host-offer-event-event-0')),
  );
}

Future<void> _settleOffer(WidgetTester tester) async {
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUi(tester);
}

final hostPeopleOfferPageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_saved_group_new',
    routeIds: const <String>['hostCreateSavedAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _newGroup(const HostSavedGroupState.creating()),
    builder: (context) => HostSavedGroupScreen(organizerId: peopleOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_people_duplicates',
    routeIds: const <String>['hostPeopleDuplicatesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _duplicates(
      HostDuplicatesState(
        status: HostDuplicatesStatus.ready,
        pairs: _pairs,
        openCount: 128,
        markedCount: 14,
        canLoadMore: true,
      ),
    ),
    builder: (context) => HostPeopleDuplicatesScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_people_duplicates_empty',
    routeIds: const <String>['hostPeopleDuplicatesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _duplicates(
      const HostDuplicatesState(status: HostDuplicatesStatus.ready),
    ),
    builder: (context) => HostPeopleDuplicatesScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_people_duplicates_loading',
    routeIds: const <String>['hostPeopleDuplicatesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _duplicates(const HostDuplicatesState.loading()),
    builder: (context) => HostPeopleDuplicatesScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_people_duplicates_error',
    routeIds: const <String>['hostPeopleDuplicatesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _duplicates(
      HostDuplicatesState(
        status: HostDuplicatesStatus.error,
        error: StateError('Duplicates could not load'),
      ),
    ),
    builder: (context) => HostPeopleDuplicatesScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_response_offer_review',
    routeIds: const <String>['hostResponseOfferReviewScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerReview(AsyncData(_review(inPeople: false))),
    builder: (context) => _offerReviewScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_response_offer_review_ready',
    routeIds: const <String>['hostResponseOfferReviewScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerReview(AsyncData(_review(inPeople: true))),
    builder: (context) => _offerReviewScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_response_offer_review_loading',
    routeIds: const <String>['hostResponseOfferReviewScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerReview(
      const AsyncLoading<HostResponseReviewDetail>(),
    ),
    builder: (context) => _offerReviewScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_response_offer_review_error',
    routeIds: const <String>['hostResponseOfferReviewScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerReview(
      AsyncError<HostResponseReviewDetail>(
        StateError('Answer could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _offerReviewScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_settings',
    routeIds: const <String>[
      'hostResponseOfferPreferencesScreen',
      'hostResponseQueryOfferPreferencesScreen',
    ],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerSettings(
      configuration: _offerConfiguration(set: true),
    ),
    builder: (context) => _offerSettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_settings_empty',
    routeIds: const <String>[
      'hostResponseOfferPreferencesScreen',
      'hostResponseQueryOfferPreferencesScreen',
    ],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerSettings(
      configuration: _offerConfiguration(set: false),
    ),
    builder: (context) => _offerSettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_settings_loading',
    routeIds: const <String>[
      'hostResponseOfferPreferencesScreen',
      'hostResponseQueryOfferPreferencesScreen',
    ],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerSettings(),
    builder: (context) => _offerSettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_settings_error',
    routeIds: const <String>[
      'hostResponseOfferPreferencesScreen',
      'hostResponseQueryOfferPreferencesScreen',
    ],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerSettings(
      error: StateError('Offer settings could not load'),
    ),
    builder: (context) => _offerSettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_selection',
    routeIds: const <String>['hostResponseQueryOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(),
    drive: _waitForOfferEvents,
    builder: (context) => const _OfferToChosenAnswers(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_selection_no_events_empty',
    routeIds: const <String>['hostResponseQueryOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(_EventsRead.none),
    drive: _settleOffer,
    builder: (context) => const _OfferToChosenAnswers(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_selection_unavailable',
    routeIds: const <String>['hostResponseQueryOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(),
    builder: (context) => HostOfferScreen.query(
      organizerId: _organizerId,
      formId: 'form',
      query: null,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_selection_loading',
    routeIds: const <String>['hostResponseQueryOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(_EventsRead.waiting),
    drive: _settleOffer,
    builder: (context) => const _OfferToChosenAnswers(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_selection_error',
    routeIds: const <String>['hostResponseQueryOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(_EventsRead.failed),
    drive: _settleOffer,
    builder: (context) => const _OfferToChosenAnswers(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_no_events_empty',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(_EventsRead.none),
    drive: _settleOffer,
    builder: (context) => HostOfferScreen(
      organizerId: _organizerId,
      responseId: 'response-1',
      recipientLabel: 'Lakshmi Venkataraman Subramaniam',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_loading',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(_EventsRead.waiting),
    drive: _settleOffer,
    builder: (context) => HostOfferScreen(
      organizerId: _organizerId,
      responseId: 'response-1',
      recipientLabel: 'Lakshmi Venkataraman Subramaniam',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_error',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _offerTo(_EventsRead.failed),
    drive: _settleOffer,
    builder: (context) => HostOfferScreen(
      organizerId: _organizerId,
      responseId: 'response-1',
      recipientLabel: 'Lakshmi Venkataraman Subramaniam',
    ),
  ),
];
