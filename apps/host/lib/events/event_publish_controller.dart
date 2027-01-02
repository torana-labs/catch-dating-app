import 'dart:math' show max;

import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_events/data/event_publication_repository.dart';
import 'package:catch_events/data/private_event_preferences_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_publish_controller.g.dart';

/// The publication screen, read through the event's setup view listener:
/// its name, whether it is published and listed, its guest settings, its saved
/// booking choice, why any of them cannot change, and its setup revision.
@riverpod
HostEventPublishState hostEventPublishController(
  Ref ref,
  HostEventRequest request,
) {
  final viewValue = catchAsyncStateFromAsyncValue(
    ref.watch(
      privateEventSetupViewProvider(
        organizerId: request.organizerId,
        eventId: request.eventId,
      ),
    ),
  );
  final defaultsRead = catchAsyncStateFromAsyncValue(
    ref.watch(managerEventSetupDefaultsViewProvider(request.organizerId)),
  );
  final view = viewValue.value;
  if (view == null) {
    return switch (viewValue) {
      CatchAsyncState(:final error?) => HostEventPublishState(
        status: HostEventPublishStatus.error,
        error: error,
      ),
      _ => const HostEventPublishState.loading(),
    };
  }
  if (view.sourceCoverage == PrivateEventSetupCoverage.missing ||
      view.summary == null) {
    return const HostEventPublishState(status: HostEventPublishStatus.missing);
  }
  final summary = view.summary!;
  final settings = summary.eventSettings;
  final published = summary.publicationState == 'published';
  // A published event books as its admission says; before that, the choice
  // is the event's booking preference.
  final now = ref.watch(appClockProvider).now().millisecondsSinceEpoch;
  final endsAt = summary.eventDetails.endTimeMillis ?? summary.startTimeMillis;
  final booking = published
      ? settings.publishedBookingMode
      : summary.eventPreferences?.resolvedValues['bookingMode'];
  return HostEventPublishState(
    status: HostEventPublishStatus.ready,
    eventTitle: summary.name,
    published: published,
    publishLock: _publishLock(summary),
    setupRevision: view.setupRevision ?? summary.setupRevision,
    listing: settings.listing,
    showGuestList: settings.showGuestList,
    priceHiddenUntilBookingOpens: settings.priceHiddenUntilBookingOpens,
    bookingMode: switch (booking) {
      'askFirst' => HostEventBookingMode.askFirst,
      'followersFirst' => HostEventBookingMode.followersFirst,
      'anyone' => HostEventBookingMode.anyone,
      _ => null,
    },
    bookingLock: summary.status != 'active'
        ? HostEventBookingLock.canceled
        : endsAt <= now
        ? HostEventBookingLock.over
        : settings.externalBookingUrl != null
        ? HostEventBookingLock.soldElsewhere
        : null,
    bookingError: published || defaultsRead.hasData ? null : defaultsRead.error,
  );
}

/// Why an unpublished event cannot be published, the reason no edit of the
/// event can lift first.
HostEventPublishLock? _publishLock(PrivateEventBasicSummary summary) {
  final readiness = summary.publicationReadiness;
  if (summary.publicationState == 'published' ||
      (readiness?.canPublish ?? false)) {
    return null;
  }
  if (summary.status != 'active') return HostEventPublishLock.canceled;
  final missing = readiness?.missing ?? const <String>[];
  return missing.contains('futureActive')
      ? HostEventPublishLock.started
      : missing.contains('organizerVisibility')
      ? HostEventPublishLock.organizerPage
      : HostEventPublishLock.details;
}

/// The commands the publication screen commits: who can find the event, its
/// guest settings, and who can book. Each is one answer; a second one waits for
/// the first and builds on what it left. None invalidates a read; the setup view
/// listener delivers each result. They return the setup revision they made.
@riverpod
class HostEventPublishCommands extends _$HostEventPublishCommands {
  static final settingsMutation = Mutation<int>();
  static final bookingMutation = Mutation<int>();

  /// One line of answers for each event.
  final _answers = <String, WritesInTurn<int>>{};

  /// What the last answer given here left, while the event's own read is still
  /// behind it.
  final _left = <String, ({int setupRevision, bool published})>{};
  final _preferencesLeft = <String, int>{};

  @override
  void build() {}

  Future<int> _inTurn(
    HostEventRequest request,
    Object action,
    Future<int> Function() write,
  ) => _answers
      .putIfAbsent(request.eventId, WritesInTurn<int>.new)
      .run(write, action: action);

  /// The event as last known: as the page shows it, or as an answer given here
  /// left it since.
  ({int setupRevision, bool published}) _newest(
    HostEventRequest request, {
    required int setupRevision,
    required bool published,
  }) {
    final left = _left[request.eventId];
    return left != null && left.setupRevision > setupRevision
        ? left
        : (setupRevision: setupRevision, published: published);
  }

  Future<int> _publish(
    HostEventRequest request, {
    required int expectedSetupRevision,
    required bool published,
    String? listing,
    bool? showGuestList,
    bool? priceHiddenUntilBookingOpens,
    String? bookingMode,
  }) async {
    final receipt = await ref
        .read(eventPublicationRepositoryProvider)
        .set(
          EventPublicationRequest(
            organizerId: request.organizerId,
            eventId: request.eventId,
            requestId: hostEventRequestId(),
            expectedSetupRevision: expectedSetupRevision,
            publicationState: published ? 'published' : 'private',
            listing: listing,
            showGuestList: showGuestList,
            priceHiddenUntilBookingOpens: priceHiddenUntilBookingOpens,
            bookingMode: bookingMode,
          ),
        );
    _left[request.eventId] = (
      setupRevision: receipt.setupRevision,
      published: receipt.publicationState == 'published',
    );
    return receipt.setupRevision;
  }

  /// Saves who can find the event through the publication command, which
  /// publishes it or takes it back.
  Future<int> saveVisibility({
    required HostEventRequest request,
    required HostEventPublishState shown,
    required HostEventVisibility visibility,
  }) async {
    requireSignedInUid(ref, action: 'change who can see the event');
    return _inTurn(request, visibility, () {
      final picked = shown.picking(visibility: visibility);
      return _publish(
        request,
        expectedSetupRevision: _newest(
          request,
          setupRevision: shown.setupRevision!,
          published: shown.published,
        ).setupRevision,
        published: picked.published,
        listing: picked.published ? picked.listing : null,
      );
    });
  }

  /// Saves what guests see. The event stays published, or not, as it is.
  Future<int> saveGuestSettings({
    required HostEventRequest request,
    required HostEventPublishState shown,
    bool? showGuestList,
    bool? priceHiddenUntilBookingOpens,
  }) async {
    requireSignedInUid(ref, action: 'change who can see the event');
    return _inTurn(request, (showGuestList, priceHiddenUntilBookingOpens), () {
      final newest = _newest(
        request,
        setupRevision: shown.setupRevision!,
        published: shown.published,
      );
      return _publish(
        request,
        expectedSetupRevision: newest.setupRevision,
        published: newest.published,
        showGuestList: showGuestList,
        priceHiddenUntilBookingOpens: priceHiddenUntilBookingOpens,
      );
    });
  }

  /// Saves who can book. A published event changes its admission through
  /// the publication command, fenced by the setup revision; an unpublished
  /// one saves the choice as its booking preference, keeping every other
  /// preference, and publishing applies it. Ask first makes each sign-up a
  /// request the host lets in; followers first lets only followers book
  /// until the day before.
  Future<int> saveBookingMode({
    required HostEventRequest request,
    required HostEventBookingMode mode,
  }) async {
    final uid = requireSignedInUid(ref, action: 'change who can book');
    return _inTurn(request, mode, () => _saveBookingMode(uid, request, mode));
  }

  Future<int> _saveBookingMode(
    String uid,
    HostEventRequest request,
    HostEventBookingMode mode,
  ) async {
    final view = await ref.readFirstValue(
      privateEventSetupViewProvider(
        organizerId: request.organizerId,
        eventId: request.eventId,
      ).future,
    );
    final summary = view.requireSummary();
    final newest = _newest(
      request,
      setupRevision: view.setupRevision ?? summary.setupRevision,
      published: summary.publicationState == 'published',
    );
    if (newest.published) {
      return _publish(
        request,
        expectedSetupRevision: newest.setupRevision,
        published: true,
        bookingMode: mode.name,
      );
    }
    final defaults = (await ref.readFirstValue(
      managerEventSetupDefaultsViewProvider(request.organizerId).future,
    )).requireDefaults();
    final saved = summary.eventPreferences;
    final preferencesRevision = max(
      saved?.revision ?? 0,
      _preferencesLeft[request.eventId] ?? 0,
    );
    final intents = (saved?.intents ?? const PrivateEventPreferenceIntents())
        .withBookingMode(EventSetupValue.set(mode.name));
    // provider-graph: ownership-repository-construction:HostEventPublishCommands._saveBookingMode:construct:PrivateEventPreferencesRepository planned CAT156 -- Booking mode is one preferences update from the publish step. PrivateEventPreferencesRepository has no generated provider yet (the preferences controller builds it the same way), so this builds the stateless facade over firebaseFunctionsProvider; route both through a generated repository provider with the CAT156 migration.
    final receipt =
        await PrivateEventPreferencesRepository(
          ref.read(firebaseFunctionsProvider),
        ).update(
          PrivateEventPreferencesUpdateRequest(
            expectedActorUid: uid,
            organizerId: request.organizerId,
            eventId: request.eventId,
            requestId: hostEventRequestId(),
            expectedSetupRevision: newest.setupRevision,
            expectedPreferencesRevision: preferencesRevision,
            reviewedDefaultsHash: defaults.preferencesHash,
            intents: intents,
          ),
        );
    _preferencesLeft[request.eventId] = preferencesRevision + 1;
    _left[request.eventId] = (
      setupRevision: receipt.setupRevision,
      published: false,
    );
    return receipt.setupRevision;
  }
}
