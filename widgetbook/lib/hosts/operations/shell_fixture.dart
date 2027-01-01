import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_crm_summary.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/data/host_requests_repository.dart';
import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_insights/data/host_attention_repository.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/host_tracking_settings_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_payments/data/organizer_refunds_repository.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/callable_read.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'role_theme.dart';

/// The organizer CRM rollup every host shell preview reads.
HostCrmSummary widgetbookHostCrmSummary(String organizerId) => HostCrmSummary(
  organizerId: organizerId,
  contactCount: 214,
  pastAttendeeCount: 148,
  repeatAttendeeCount: 37,
  linkedAccountCount: 92,
  importedContactCount: 61,
  whatsappOptInCount: 74,
  smsOptInCount: 29,
  truncated: false,
  inAppReadiness: HostCrmChannelReadiness.currentEventOnly,
  whatsappReadiness: HostCrmChannelReadiness.providerSetupRequired,
  smsReadiness: HostCrmChannelReadiness.providerAndDltSetupRequired,
);

class WidgetbookHostShellScope extends StatelessWidget {
  const WidgetbookHostShellScope({
    super.key,
    required this.child,
    this.uid = 'design-host-owner',
    this.hostedOrganizers,
    this.ownedOrganizers,
    this.hostProfileStream,
    this.hostedOrganizersStream,
    this.ownedOrganizersStream,
    this.organizerEventStreams = const {},
    this.settledAt,
    this.hostedOrganizersValue,
    this.organizerEventValues = const {},
    this.analyticsRepository = const HostFixtureAnalyticsRepository(),
    this.themeMode = ThemeMode.light,
  });

  final Widget child;
  final String? uid;
  final List<Organizer>? hostedOrganizers;
  final List<Organizer>? ownedOrganizers;
  final Stream<HostProfile?>? hostProfileStream;
  final Stream<List<Organizer>>? hostedOrganizersStream;
  final Stream<List<Organizer>>? ownedOrganizersStream;
  final Map<String, Stream<List<Event>>> organizerEventStreams;

  /// When set, the organizers, each organizer's events from this day, its
  /// requests and its attention queue start settled instead of arriving on a
  /// stream. A golden needs this: it disables tickers, and a consumer under
  /// a disabled ticker pauses its providers, so a stream never delivers.
  final DateTime? settledAt;

  /// The hosted organizers read as a settled value; it wins over
  /// [hostedOrganizersStream] and [hostedOrganizers].
  final AsyncValue<List<Organizer>>? hostedOrganizersValue;

  /// Settled events per organizer id, read when [settledAt] is set.
  final Map<String, AsyncValue<List<Event>>> organizerEventValues;
  final HostAnalyticsRepository analyticsRepository;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    final effectiveHostedOrganizers =
        hostedOrganizers ?? HostOperationsFixtures.organizers;
    final effectiveOwnedOrganizers =
        ownedOrganizers ??
        [
          HostOperationsFixtures.primaryOrganizer,
          HostOperationsFixtures.dinnerOrganizer,
        ];
    final effectiveUid = uid ?? widgetbookHostUid;
    final eventOrganizerIds = <String>{
      for (final organizer in HostOperationsFixtures.organizers) organizer.id,
      for (final organizer in effectiveHostedOrganizers) organizer.id,
      for (final organizer in effectiveOwnedOrganizers) organizer.id,
      ...organizerEventStreams.keys,
      ...organizerEventValues.keys,
    };
    final settledAt = this.settledAt;
    final hostedValue =
        hostedOrganizersValue ??
        (settledAt == null ? null : AsyncData(effectiveHostedOrganizers));
    final organizersById = <String, Organizer>{
      for (final organizer in HostOperationsFixtures.organizers)
        organizer.id: organizer,
      for (final organizer in effectiveHostedOrganizers)
        organizer.id: organizer,
      for (final organizer in effectiveOwnedOrganizers) organizer.id: organizer,
    };
    final overrides = [
      if (settledAt == null) ...[
        watchActiveEventsForOrganizerProvider.overrideWith(
          (ref, query) =>
              organizerEventStreams[query.organizerId] ??
              Stream<List<Event>>.value(
                HostOperationsFixtures.eventsByOrganizer[query.organizerId] ??
                    const [],
              ),
        ),
        hostOrganizerRequestsProvider.overrideWith(
          (ref, organizerId) =>
              Stream.value(const HostRequests(rows: [], complete: true)),
        ),
        hostAttentionProjectionProvider.overrideWith(
          (ref, organizerId) => Stream.value(
            HostAttentionProjection(
              organizerId: organizerId,
              policyVersion: hostAttentionPolicyVersion,
              items: widgetbookTodayAttentionItems(
                HostOperationsFixtures.eventsByOrganizer[organizerId] ??
                    const [],
                DateTime.now(),
              ),
              coverage: hostAttentionCatalogCoverage,
              evaluatedAt: null,
              sourceCoverage: HostAttentionSourceCoverage.complete,
            ),
          ),
        ),
      ],
      hostEventsTimelineControllerProvider.overrideWith2(
        (_) => _WidgetbookHostEventsTimelineController(organizerEventStreams),
      ),
      uidProvider.overrideWithValue(AsyncData<String?>(uid)),
      // Frames show Host after the session's landing: an account that runs
      // nothing sees Today's empty state, as after "Not now" on "How will
      // you host?", instead of waiting on its duties to pick a landing.
      hostLandingRoutedProvider(
        effectiveUid,
      ).overrideWithBuild((ref, notifier) => true),
      watchHostProfileProvider(effectiveUid).overrideWith(
        (ref) =>
            hostProfileStream ??
            Stream<HostProfile?>.value(HostOperationsFixtures.hostProfile),
      ),
      if (hostedValue != null)
        watchOrganizersHostedByProvider(
          effectiveUid,
        ).overrideWithValue(hostedValue)
      else
        watchOrganizersHostedByProvider(effectiveUid).overrideWith(
          (ref) =>
              hostedOrganizersStream ??
              Stream<List<Organizer>>.value(effectiveHostedOrganizers),
        ),
      // No agent waits for an answer and no guest for a refund.
      organizerRefundsRepositoryProvider.overrideWithValue(const _NoRefunds()),
      // The controller keeps its read for two minutes, a timer that would
      // outlive a closed preview, so a settled one starts with the answer.
      if (settledAt != null)
        for (final organizer in effectiveOwnedOrganizers)
          organizerRefundsControllerProvider(organizer.id).overrideWithBuild(
            (ref, notifier) => const OrganizerRefundsState(refunds: []),
          ),
      agentApprovalsProvider.overrideWith((ref, session) => const []),
      if (settledAt != null) ...[
        // The session follows the fixture's uid, the attendance outbox is
        // empty, and the thirty-day report is the fixture report.
        authenticatedSessionProvider.overrideWith(authenticatedSession),
        hostTodayAttendanceOutboxProvider(
          effectiveUid,
        ).overrideWithValue(const AsyncData(HostAttendanceOutboxSummary([]))),
        hostAnalyticsProvider.overrideWith2(
          (_) => _SettledHostAnalytics(settledAt),
        ),
      ],
      if (settledAt != null)
        watchOrganizersOwnedByProvider(
          effectiveUid,
        ).overrideWithValue(AsyncData(effectiveOwnedOrganizers))
      else
        watchOrganizersOwnedByProvider(effectiveUid).overrideWith(
          (ref) =>
              ownedOrganizersStream ??
              Stream<List<Organizer>>.value(effectiveOwnedOrganizers),
        ),
      // Providers that compose the fakes above re-run here. Left alone, an
      // unoverridden provider lives in the outermost scope (the golden
      // harness wraps every case in one) and reads the real backend there.
      hostOperableOrganizersProvider(
        effectiveUid,
      ).overrideWith((ref) => hostOperableOrganizers(ref, effectiveUid)),
      hostOrganizerSelectionProvider.overrideWith2(
        (_) => HostOrganizerSelection(),
      ),
      hostTodayControllerProvider.overrideWith(hostTodayController),
      hostOrganizerEditControllerProvider.overrideWithValue(
        const _NoopHostOrganizerEditActions(),
      ),
      hostAnalyticsRepositoryProvider.overrideWithValue(analyticsRepository),
      hostTrackingSettingsRepositoryProvider.overrideWithValue(
        const _WidgetbookTrackingSettingsRepository(),
      ),
      hostTrackingSettingsProvider.overrideWith(
        (ref, organizerId) => const _WidgetbookTrackingSettingsRepository()
            .watch(organizerId, canEdit: true),
      ),
    ];
    for (final organizerId in eventOrganizerIds) {
      final organizer = organizersById[organizerId];
      if (organizer != null) {
        final page = buildOrganizerPage(
          organizer,
          events:
              HostOperationsFixtures.eventsByOrganizer[organizerId] ?? const [],
        );
        overrides.add(
          organizerDetailViewModelProvider(organizerId).overrideWithValue(
            AsyncData<OrganizerDetailViewModel?>(
              OrganizerDetailViewModel(
                page: page,
                organizer: organizer,
                isHost: true,
                isMember: false,
                upcomingEvents: page.upcomingEvents,
                userProfile: uid == null ? null : HostOperationsFixtures.owner,
                uid: uid,
                isAuthenticated: uid != null,
              ),
            ),
          ),
        );
      }
      overrides.addAll([
        watchEventsForOrganizerProvider(organizerId).overrideWith(
          (ref) =>
              organizerEventStreams[organizerId] ??
              Stream<List<Event>>.value(
                HostOperationsFixtures.eventsByOrganizer[organizerId] ??
                    const [],
              ),
        ),
        hostCrmSummaryProvider(
          organizerId,
        ).overrideWithValue(AsyncData(widgetbookHostCrmSummary(organizerId))),
      ]);
      if (settledAt != null) {
        final events =
            HostOperationsFixtures.eventsByOrganizer[organizerId] ?? const [];
        overrides.addAll([
          watchActiveEventsForOrganizerProvider(
            ActiveOrganizerEventsQuery(
              organizerId: organizerId,
              day: settledAt,
            ),
          ).overrideWithValue(
            organizerEventValues[organizerId] ?? AsyncData(events),
          ),
          hostOrganizerRequestsProvider(organizerId).overrideWithValue(
            const AsyncData(HostRequests(rows: [], complete: true)),
          ),
          hostAttentionProjectionProvider(organizerId).overrideWithValue(
            AsyncData(
              HostAttentionProjection(
                organizerId: organizerId,
                policyVersion: hostAttentionPolicyVersion,
                items: widgetbookTodayAttentionItems(events, settledAt),
                coverage: hostAttentionCatalogCoverage,
                evaluatedAt: null,
                sourceCoverage: HostAttentionSourceCoverage.complete,
              ),
            ),
          ),
        ]);
      }
    }

    return WidgetbookAppRoleBoundary(
      role: AppRole.host,
      child: WidgetbookFixtureScope(
        overrides: overrides,
        child: WidgetbookThemedHostPreview(themeMode: themeMode, child: child),
      ),
    );
  }
}

/// The fixture report, settled on the frame it is first read.
class _SettledHostAnalytics extends HostAnalytics {
  _SettledHostAnalytics(this.fetchedAt);

  final DateTime fetchedAt;

  @override
  Future<CachedRead<HostAnalyticsReport>> build(HostAnalyticsRead read) =>
      SynchronousFuture(
        CachedRead(
          data: HostOperationsFixtures.analyticsReport,
          fetchedAt: fetchedAt,
        ),
      );
}

List<HostAttentionItem> widgetbookTodayAttentionItems(
  Iterable<Event> events,
  DateTime now,
) {
  final event = events.firstOrNull;
  if (event == null) return const <HostAttentionItem>[];
  return <HostAttentionItem>[
    HostAttentionItem(
      id: 'widgetbook-attention-${event.id}',
      kind: HostAttentionKind.eventWaitlistReview,
      scope: HostAttentionScope.event,
      sourceOwner: HostAttentionSourceOwner.events,
      sourceId: event.id,
      sourceRevision: 'widgetbook-${event.waitlistCount}',
      eventId: event.id,
      status: HostAttentionStatus.open,
      consequence: HostAttentionConsequence.risksGuestExperience,
      blocking: false,
      urgency: HostAttentionUrgency.immediate,
      destination: HostAttentionDestination(
        route: HostAttentionDestinationRoute.hostEventManage,
        section: 'guests',
        eventId: event.id,
      ),
      context: HostAttentionContext(
        eventName: event.title,
        count: event.waitlistCount == 0 ? 6 : event.waitlistCount,
      ),
      dedupeKey: 'eventWaitlistReview:${event.id}',
      policyVersion: 1,
      resolutionVersion: 1,
      assignedHostUid: null,
      openedAt: now,
      dueAt: event.startTime.subtract(const Duration(hours: 24)),
      expiresAt: event.endTime,
    ),
  ];
}

class _WidgetbookHostEventsTimelineController
    extends HostEventsTimelineController {
  _WidgetbookHostEventsTimelineController(this.eventStreamsByOrganizer);

  final Map<String, Stream<List<Event>>> eventStreamsByOrganizer;

  @override
  Future<HostEventsTimelineData> build(
    HostEventsTimelineRequest request,
  ) async {
    final stream =
        eventStreamsByOrganizer[request.organizerId] ??
        Stream<List<Event>>.value(
          HostOperationsFixtures.eventsByOrganizer[request.organizerId] ??
              const [],
        );
    final events = await _readWidgetbookEvents(ref, stream);
    return HostEventsTimelineData(
      pastEvents: events
          .where((event) => !event.endTime.isAfter(request.sessionBoundary))
          .toList(growable: false),
      pastCursor: null,
      hasMorePast: false,
    );
  }
}

Future<List<Event>> _readWidgetbookEvents(
  Ref ref,
  Stream<List<Event>> stream,
) async {
  final completer = Completer<List<Event>>();
  late final StreamSubscription<List<Event>> subscription;
  subscription = stream.listen(
    (events) {
      if (!completer.isCompleted) completer.complete(events);
      unawaited(subscription.cancel());
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!completer.isCompleted) completer.completeError(error, stackTrace);
      unawaited(subscription.cancel());
    },
  );
  ref.onDispose(() => unawaited(subscription.cancel()));
  return completer.future;
}

final class _NoopHostOrganizerEditActions implements HostOrganizerEditActions {
  const _NoopHostOrganizerEditActions();

  @override
  Future<void> updateOrganizer({
    required String organizerId,
    required UpdateOrganizerPatch patch,
  }) async {}

  @override
  Future<List<HostPickedOrganizerPhoto>> pickOrganizerPhotos({
    int? limit,
  }) async => const [];

  @override
  Future<HostPickedOrganizerLogo?> pickOrganizerLogo() async => null;

  @override
  Future<HostOrganizerMediaSaveResult> updateOrganizerMedia({
    required Organizer organizer,
    List<HostOrganizerMediaInput>? photoInputs,
    HostPickedOrganizerLogo? logo,
    bool removeLogo = false,
    ValueChanged<HostOrganizerMediaProgress>? onProgress,
  }) async => HostOrganizerMediaSaveResult(
    photoInputs: photoInputs,
    logo: logo,
    failures: const {},
    attached: true,
  );

  @override
  Future<void> discardOrganizerMedia({
    required List<HostOrganizerMediaInput> photoInputs,
    HostPickedOrganizerLogo? logo,
  }) async {}
}

class _WidgetbookTrackingSettingsRepository
    implements HostTrackingSettingsRepository {
  const _WidgetbookTrackingSettingsRepository();
  @override
  Stream<HostTrackingSettings> watch(
    String organizerId, {
    required bool canEdit,
  }) => Stream.value(
    HostTrackingSettings.fromDocument(null, organizerId, canEdit: canEdit),
  );
  @override
  Future<HostTrackingSettings> save(
    SetOrganizerTrackingSettingsCallableRequest request,
  ) async => HostTrackingSettings(
    organizerId: request.organizerId,
    revision: request.expectedRevision + 1,
    metaPixelId: request.metaPixelId,
    googleMeasurementId: request.googleMeasurementId,
    enabled: false,
    publicationAllowed: false,
    canEdit: true,
    editBlockedReason: 'none',
  );
}

class _NoRefunds implements OrganizerRefundsRepository {
  const _NoRefunds();

  @override
  Future<List<OrganizerRefund>> list({required String organizerId}) async =>
      const [];

  @override
  Future<List<OrganizerRefund>> confirm({
    required String organizerId,
    required OrganizerRefund refund,
  }) async => const [];
}
