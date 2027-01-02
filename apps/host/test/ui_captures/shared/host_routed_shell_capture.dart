// Capture fi// Capture fi// Capture fixtur// Capture fixtures sh// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.

import 'dart:async' hide AsyncError;

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/data/host_requests_repository.dart';
import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/routing/shell/host_shell_screen.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_insights/data/host_attention_repository.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_payments/data/organizer_refunds_repository.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show AsyncData, AsyncError, AsyncLoading, AsyncValue;
import 'package:flutter_test/flutter_test.dart' show Fake;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HostRoutedShellCapture extends StatefulWidget {
  const HostRoutedShellCapture({
    super.key,
    required this.initialLocation,
    required this.activeIndex,
    required this.child,
  });

  final String initialLocation;

  /// Which index route shows [child]: 0 Today, 1 Events, 2 Audience and
  /// 3 Inbox (both under People), 4 Organizer.
  final int activeIndex;
  final Widget child;

  @override
  State<HostRoutedShellCapture> createState() => HostRoutedShellCaptureState();
}

class HostRoutedShellCaptureState extends State<HostRoutedShellCapture> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    AppConfig.configureEntrypointRole(AppRole.host);
    _router = GoRouter(
      initialLocation: widget.initialLocation,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              HostShellScreen(navigationShell: navigationShell),
          branches: [
            _branch([('/host/today', 0)]),
            _branch([('/host/events', 1)]),
            _branch([('/host/audience', 2), ('/host/inbox', 3)]),
            _branch([('/host/organizer', 4)]),
          ],
        ),
      ],
    );
  }

  StatefulShellBranch _branch(List<(String, int)> indexes) {
    return StatefulShellBranch(
      routes: [
        for (final (path, index) in indexes)
          GoRoute(
            path: path,
            builder: (context, state) => index == widget.activeIndex
                ? widget.child
                : const SizedBox.shrink(),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _router.dispose();
    AppConfig.resetEntrypointRoleOverrideForTesting();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppConfig.configureEntrypointRole(AppRole.host);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: Theme.of(context),
      routerConfig: _router,
      builder: MaterialSdkBridge.builder(),
    );
  }
}

List<Object> hostOperationsProviderOverrides({
  List<OrganizerProgramListRow> programRows = const [],
  List<Organizer>? hostedOrganizers,
  List<Organizer>? ownedOrganizers,
  AsyncValue<HostProfile?>? hostProfile,
  AsyncValue<List<Organizer>>? hostedOrganizersAsync,
  AsyncValue<List<Organizer>>? ownedOrganizersAsync,
  Map<String, AsyncValue<List<Event>>> organizerEvents = const {},
  HostAnalyticsRepository analyticsRepository =
      const HostFixtureAnalyticsRepository(),
  Map<String, List<HostAttentionItem>>? attentionByOrganizer,
  List<AgentApproval> agentApprovals = const [],
  List<OrganizerRefund> refunds = const [],
}) {
  final uid = HostOperationsFixtures.hostUid;
  final hosted = hostedOrganizers ?? HostOperationsFixtures.organizers;
  final owned =
      ownedOrganizers ??
      [
        HostOperationsFixtures.primaryOrganizer,
        HostOperationsFixtures.dinnerOrganizer,
      ];
  final eventOrganizerIds = <String>{
    for (final organizer in HostOperationsFixtures.organizers) organizer.id,
    for (final organizer in hosted) organizer.id,
    for (final organizer in owned) organizer.id,
    ...organizerEvents.keys,
  };
  final organizersById = <String, Organizer>{
    for (final organizer in HostOperationsFixtures.organizers)
      organizer.id: organizer,
    for (final organizer in hosted) organizer.id: organizer,
    for (final organizer in owned) organizer.id: organizer,
  };
  final timelineEventsByOrganizer = <String, List<Event>>{
    for (final organizerId in eventOrganizerIds)
      organizerId: switch (organizerEvents[organizerId]) {
        AsyncData<List<Event>>(:final value) => value,
        _ =>
          HostOperationsFixtures.eventsByOrganizer[organizerId] ??
              const <Event>[],
      },
  };

  return [
    watchActiveEventsForOrganizerProvider.overrideWith(
      (ref, query) => switch (organizerEvents[query.organizerId]) {
        AsyncError(:final error) => Stream.error(error),
        AsyncLoading() => const Stream.empty(),
        _ => Stream.value(
          timelineEventsByOrganizer[query.organizerId] ?? const <Event>[],
        ),
      },
    ),
    hostOrganizerRequestsProvider.overrideWith(
      (ref, organizerId) =>
          Stream.value(const HostRequests(rows: [], complete: true)),
    ),
    organizerRefundsRepositoryProvider.overrideWithValue(
      _CaptureRefunds(refunds),
    ),
    agentApprovalsProvider.overrideWith((ref, session) async => agentApprovals),
    hostAttentionProjectionProvider.overrideWith(
      (ref, organizerId) => Stream.value(
        HostAttentionProjection(
          organizerId: organizerId,
          policyVersion: hostAttentionPolicyVersion,
          items:
              attentionByOrganizer?[organizerId] ??
              captureTodayAttentionItems(
                timelineEventsByOrganizer[organizerId] ?? const <Event>[],
                HostOperationsFixtures.now,
              ),
          coverage: hostAttentionCatalogCoverage,
          evaluatedAt: HostOperationsFixtures.now,
          sourceCoverage: HostAttentionSourceCoverage.complete,
        ),
      ),
    ),
    hostTodayAttendanceOutboxProvider.overrideWith(
      (ref, accountId) async => const HostAttendanceOutboxSummary([]),
    ),
    hostAnalyticsDeviceTimezoneProvider.overrideWith(
      (ref) async => 'Asia/Kolkata',
    ),
    hostEventsTimelineControllerProvider.overrideWith2(
      (_) => CaptureHostEventsTimelineController(timelineEventsByOrganizer),
    ),
    uidProvider.overrideWithValue(AsyncData<String?>(uid)),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream.value(HostOperationsFixtures.owner),
    ),
    if (hostProfile == null)
      watchHostProfileProvider(
        uid,
      ).overrideWith((ref) => Stream.value(HostOperationsFixtures.hostProfile))
    else
      watchHostProfileProvider(uid).overrideWithValue(hostProfile),
    if (hostedOrganizersAsync == null)
      watchOrganizersHostedByProvider(
        uid,
      ).overrideWith((ref) => Stream.value(hosted))
    else
      watchOrganizersHostedByProvider(
        uid,
      ).overrideWithValue(hostedOrganizersAsync),
    if (ownedOrganizersAsync == null)
      watchOrganizersOwnedByProvider(
        uid,
      ).overrideWith((ref) => Stream.value(owned))
    else
      watchOrganizersOwnedByProvider(
        uid,
      ).overrideWithValue(ownedOrganizersAsync),
    hostOrganizerEditControllerProvider.overrideWithValue(
      const CaptureNoopHostOrganizerEditActions(),
    ),
    hostAnalyticsRepositoryProvider.overrideWithValue(analyticsRepository),
    for (final organizerId in eventOrganizerIds)
      organizerEventDraftsProvider(
        organizerId: organizerId,
      ).overrideWithValue(const AsyncData<List<EventDraft>>([])),
    for (final organizer in organizersById.values)
      organizerDetailViewModelProvider(organizer.id).overrideWithValue(
        AsyncData<OrganizerDetailViewModel?>(
          _pagePreview(
            organizer,
            uid: uid,
            events: switch (organizerEvents[organizer.id]) {
              AsyncData<List<Event>>(:final value) => value,
              _ =>
                HostOperationsFixtures.eventsByOrganizer[organizer.id] ??
                    const <Event>[],
            },
          ),
        ),
      ),
    for (final organizerId in eventOrganizerIds)
      if (organizerEvents.containsKey(organizerId))
        watchEventsForOrganizerProvider(
          organizerId,
        ).overrideWithValue(organizerEvents[organizerId]!)
      else
        watchEventsForOrganizerProvider(organizerId).overrideWith(
          (ref) => Stream.value(
            HostOperationsFixtures.eventsByOrganizer[organizerId] ??
                const <Event>[],
          ),
        ),
  ];
}

OrganizerDetailViewModel _pagePreview(
  Organizer organizer, {
  required String uid,
  required List<Event> events,
}) {
  final page = buildOrganizerPage(organizer, events: events);
  return OrganizerDetailViewModel(
    page: page,
    organizer: organizer,
    isHost: true,
    isMember: false,
    upcomingEvents: page.upcomingEvents,
    userProfile: HostOperationsFixtures.owner,
    uid: uid,
    isAuthenticated: true,
  );
}

List<HostAttentionItem> captureTodayAttentionItems(
  Iterable<Event> events,
  DateTime now,
) => [
  for (final event in events)
    if (event.waitlistCount > 0 &&
        !event.effectiveEventPolicy.admissionPolicy.manualApprovalRequired)
      HostAttentionItem(
        id: 'capture-attention-${event.id}',
        kind: HostAttentionKind.eventWaitlistReview,
        scope: HostAttentionScope.event,
        sourceOwner: HostAttentionSourceOwner.events,
        sourceId: event.id,
        sourceRevision: 'capture-${event.waitlistCount}',
        eventId: event.id,
        status: HostAttentionStatus.open,
        consequence: HostAttentionConsequence.risksGuestExperience,
        blocking: false,
        urgency: event.startTime.difference(now) <= const Duration(hours: 24)
            ? HostAttentionUrgency.immediate
            : event.startTime.difference(now) <= const Duration(hours: 72)
            ? HostAttentionUrgency.soon
            : HostAttentionUrgency.upcoming,
        destination: HostAttentionDestination(
          route: HostAttentionDestinationRoute.hostEventManage,
          section: 'guests',
          eventId: event.id,
        ),
        context: HostAttentionContext(
          eventName: event.title,
          count: event.waitlistCount,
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

class CaptureHostEventsTimelineController extends HostEventsTimelineController {
  CaptureHostEventsTimelineController(this.eventsByOrganizer);

  final Map<String, List<Event>> eventsByOrganizer;

  @override
  Future<HostEventsTimelineData> build(
    HostEventsTimelineRequest request,
  ) async {
    final events = eventsByOrganizer[request.organizerId] ?? const <Event>[];
    return HostEventsTimelineData(
      pastEvents: events
          .where((event) => !event.endTime.isAfter(request.sessionBoundary))
          .toList(growable: false),
      pastCursor: null,
      hasMorePast: false,
    );
  }
}

final class CaptureNoopHostOrganizerEditActions
    implements HostOrganizerEditActions {
  const CaptureNoopHostOrganizerEditActions();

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

/// The refunds an owner still makes by hand: none unless a capture says so.
class _CaptureRefunds extends Fake implements OrganizerRefundsRepository {
  _CaptureRefunds(this._refunds);

  final List<OrganizerRefund> _refunds;

  @override
  Future<List<OrganizerRefund>> list({required String organizerId}) async =>
      _refunds;
}
