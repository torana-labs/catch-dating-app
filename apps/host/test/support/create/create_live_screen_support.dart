import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_screen.dart';
import 'package:catch_host_app/create/event_publication_controller.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_media_service.dart';
import 'package:catch_host_app/create/private_event_preferences_controller.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../event_controller_test_support.dart';

final _hash = 'a' * 64;

final _defaults = ManagerEventSetupDefaults(
  organizerId: 'organizer-1',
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

/// What the next details command does.
enum DetailsAnswer {
  saved,

  /// Never arrives.
  offline,

  /// Applied, but the answer is lost.
  answerLost,

  /// Turned down.
  refused,
}

/// The server's side of one private event.
class FakeDetailsServer {
  int revision = 2;
  List<UploadedPhoto> photos = const [];
  final next = <DetailsAnswer>[];
  final sent = <PrivateEventDetailsUpdateRequest>[];
  void Function() onCommit = () {};
  final _receipts = <String, int>{};

  List<String> get names => [for (final photo in photos) photoName(photo.url)];

  PrivateEventBasicSummary get event => PrivateEventBasicSummary(
    eventId: 'event-1',
    organizerId: 'organizer-1',
    setupRevision: revision,
    name: 'Tuesday Trivia Night',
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
    eventDetails: PrivateEventDetailsSnapshot(eventPhotos: photos),
  );

  Future<PrivateEventCreateReceipt> write(
    PrivateEventDetailsUpdateRequest request,
  ) async {
    sent.add(request);
    final answer = next.isEmpty ? DetailsAnswer.saved : next.removeAt(0);
    if (answer == DetailsAnswer.offline) throw StateError('offline');
    final earlier = _receipts[request.requestId];
    if (earlier == null) {
      if (answer == DetailsAnswer.refused) {
        throw FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'This event cannot take photos.',
        );
      }
      photos = request.details.eventPhotos ?? photos;
      _receipts[request.requestId] = ++revision;
      onCommit();
      if (answer == DetailsAnswer.answerLost) {
        throw StateError('connection lost');
      }
    }
    return PrivateEventCreateReceipt(
      eventId: 'event-1',
      setupRevision: _receipts[request.requestId]!,
      replayed: earlier != null,
    );
  }
}

/// A photo's file name in the addresses [FakeEventImages] gives.
String photoName(String url) => Uri.parse(url).pathSegments.last;

UploadedPhoto uploadedPhoto(String name, {int position = 0}) =>
    UploadedPhoto.fromUpload(
      url: 'https://example.test/$name',
      storagePath: 'events/event-1/media/$name/original.jpg',
      position: position,
      now: DateTime(2026),
    );

/// The phone's photo picker and Storage. Names in [failing] fail to upload.
class FakeEventImages extends FakeImageUploadRepository {
  List<String> picks = const [];
  final failing = <String>{};
  final uploads = <String>[];

  /// Uploads wait for it when set.
  Completer<void>? gate;

  @override
  Future<List<XFile>> pickImages({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
    int? limit,
  }) async => [for (final name in picks) XFile(name)];

  @override
  Future<UploadedImage> uploadEventPhotoWithMetadata({
    required String eventId,
    required int position,
    required XFile image,
    String? mediaId,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    uploads.add(image.path);
    await gate?.future;
    if (failing.contains(image.path)) throw StateError('upload failed');
    final photo = uploadedPhoto(image.path);
    return UploadedImage(url: photo.url, storagePath: photo.storagePath);
  }
}

/// The organizer's saved places, delivered as the listener would.
class FakeVenues implements OrganizerEventVenueRepository {
  FakeVenues([List<OrganizerEventVenue> venues = const []])
    : venues = [...venues];

  final List<OrganizerEventVenue> venues;
  final saved = <OrganizerEventVenue>[];
  Object? error;
  Completer<void>? gate;
  final _changes = StreamController<void>.broadcast();

  List<OrganizerEventVenue> get _active => [
    for (final venue in venues)
      if (venue.status == OrganizerEventVenueStatus.active) venue,
  ];

  @override
  Stream<List<OrganizerEventVenue>> watchActive(String organizerId) async* {
    yield _active;
    yield* _changes.stream.map((_) => _active);
  }

  @override
  Future<OrganizerEventVenue> upsert({
    required String organizerId,
    required String label,
    required Map<String, Object?> meetingLocation,
    String? venueId,
    int? defaultEventCapacity,
    OrganizerEventVenueStatus status = OrganizerEventVenueStatus.active,
  }) async {
    await gate?.future;
    if (error case final error?) throw error;
    final venue = OrganizerEventVenue(
      organizerId: organizerId,
      venueId: venueId ?? 'venue-${venues.length + 1}',
      label: label,
      meetingLocation: EventMeetingLocation.fromJson(meetingLocation),
      defaultEventCapacity: defaultEventCapacity,
      status: status,
    );
    saved.add(venue);
    venues
      ..removeWhere((other) => other.venueId == venue.venueId)
      ..add(venue);
    _changes.add(null);
    return venue;
  }
}

class _Drafts extends CreateEventDraftController {
  _Drafts(this.kept);

  final List<EventDraft> kept;

  @override
  Future<EventDraft?> saveDraft(EventDraft draft) async {
    kept.add(draft);
    return draft;
  }

  @override
  Future<void> deleteDraft({
    required String organizerId,
    required String draftId,
  }) async => kept.removeWhere((draft) => draft.id == draftId);
}

class _NoDefaults extends HostEventSetupDefaultViewReads {
  _NoDefaults() : super(FakeFirebaseFirestore());

  @override
  Stream<ManagerEventSetupDefaultsView> watch(String organizerId) =>
      Stream.error(StateError('no defaults view'));
}

/// The live create screen over the real create and setup controllers.
class CreateScreenHarness {
  CreateScreenHarness({
    FakeDetailsServer? server,
    FakeEventImages? images,
    FakeVenues? venues,
  }) : server = server ?? FakeDetailsServer(),
       images = images ?? FakeEventImages(),
       venues = venues ?? FakeVenues();

  final FakeDetailsServer server;
  final FakeEventImages images;
  final FakeVenues venues;
  late final ProviderContainer container;

  static final organizer = buildOrganizer(
    id: 'organizer-1',
    name: 'Lantern Lane Social',
    hostUserId: 'owner-1',
    ownerUserId: 'owner-1',
    hostUserIds: const ['owner-1', 'host-1'],
    locationCityId: 'in-mh-mumbai',
    locationMarketId: 'in-mh-mumbai',
  );

  /// The drafts Create kept on the phone, newest last.
  final kept = <EventDraft>[];

  /// [frame] puts the screen inside what the app draws around it. A reopened
  /// draft shows what is left of it on a phone; without [whatsLeft] its basics
  /// open from there.
  Future<void> pump(
    WidgetTester tester, {
    double width = 390,
    double textScale = 1,
    EventDraft Function(EventDraft draft)? draft,
    Widget Function(Widget page)? frame,
    bool whatsLeft = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = Size(width, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final events = setupViewFeed(
      ({required organizerId, required eventId}) async => server.event,
      organizerId: 'organizer-1',
      eventId: 'event-1',
    );
    server.onCommit = events.refresh;
    final defaults = defaultsViewFeed((_) async => _defaults, 'organizer-1');
    container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        createEventDraftControllerProvider.overrideWith(() => _Drafts(kept)),
        imageUploadRepositoryProvider.overrideWithValue(images),
        organizerEventVenueRepositoryProvider.overrideWithValue(venues),
        hostEventSetupDefaultViewReadsProvider.overrideWithValue(_NoDefaults()),
        watchActiveEventsForOrganizerProvider.overrideWith(
          (ref, query) => Stream.value(const <Event>[]),
        ),
        privateEventSetupViewProvider(
          organizerId: 'organizer-1',
          eventId: 'event-1',
        ).overrideWith((ref) => events.stream),
        managerEventSetupDefaultsViewProvider(
          'organizer-1',
        ).overrideWith((ref) => defaults.stream),
        privateEventDetailsDependenciesProvider.overrideWith((ref) {
          final media = ref.watch(privateEventMediaServiceProvider);
          return PrivateEventDetailsDependencies(
            write: refreshingAfter(server.write, [events]),
            pickPhotos: (scope) => media.pick(userId: scope.userId),
            uploadPhotos: (scope, photos) => media.upload(
              userId: scope.userId,
              eventId: scope.eventId,
              photos: photos,
            ),
          );
        }),
        privateEventPreferencesDependenciesProvider.overrideWithValue(
          PrivateEventPreferencesDependencies(
            write: (_) async => throw StateError('not in this test'),
          ),
        ),
        eventPublicationDependenciesProvider.overrideWithValue(
          EventPublicationDependencies(
            write: (_) async => throw StateError('not in this test'),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(uidProvider, (_, _) {});
    final start = EventDraft(
      id: 'draft-1',
      organizerId: 'organizer-1',
      savedAt: DateTime(2026, 11, 27),
      name: 'Tuesday Trivia Night',
      activityKind: 'pubQuiz',
      eventLocalDate: '2026-12-01',
      eventLocalStartTime: '19:30',
      eventCreateReceiptEventId: 'event-1',
    );
    final page = CreateScreen(
      organizer: organizer,
      userId: 'host-1',
      initialDraft: draft?.call(start) ?? start,
      now: DateTime(2026, 11, 27),
    );
    await show(tester, frame?.call(page) ?? page, textScale: textScale);
    final basics = find.byKey(const ValueKey<String>('create-left-basics'));
    if (!whatsLeft && basics.evaluate().isNotEmpty) {
      await tester.tap(basics);
      await pumpFeatureUi(tester);
    }
  }

  /// Replaces the page, as leaving it does.
  Future<void> show(
    WidgetTester tester,
    Widget page, {
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: catchNoticeOverlayBuilder(context, child),
          ),
          home: page,
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }
}
