// Empty, loading and failed states of Organizer and Insights: each entry draws the route's own
// screen with one read still waiting, refused, or answered with nothing.

import 'dart:async';

import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/insights/host_event_report_screen.dart';
import 'package:catch_host_app/insights/host_event_report_state.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_host_app/insights/host_insights_screen.dart';
import 'package:catch_host_app/organizer/agent_activity_screen.dart';
import 'package:catch_host_app/organizer/agents_screen.dart';
import 'package:catch_host_app/organizer/bill_screen.dart';
import 'package:catch_host_app/organizer/help_screen.dart';
import 'package:catch_host_app/organizer/journey_screen.dart';
import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/organizer/memberships/host_memberships_state.dart';
import 'package:catch_host_app/organizer/memberships_screen.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_host_app/organizer/profile_preview_screen.dart';
import 'package:catch_host_app/organizer/sales_screen.dart';
import 'package:catch_host_app/organizer/team/access_screen.dart';
import 'package:catch_host_app/organizer/team/host_agents_screen.dart';
import 'package:catch_host_app/organizer/team_screen.dart';
import 'package:catch_host_app/organizer/tracking/host_tracking_settings_screen.dart';
import 'package:catch_host_app/organizer/web_address_screen.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/host_tracking_settings_repository.dart';
import 'package:catch_organizers/data/organizer_journey_repository.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_activity.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_journey.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/empty_host_sales.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/shared/marketing_host_report_event.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_captures.dart';
import '../../support/organizer/organizer_fixtures.dart';
import '../shared/host_insights_capture.dart';
import '../shared/host_routed_shell_capture.dart';

final _organizer = organizerCaptureOrganizer;
final _id = _organizer.id;
final _offline = StateError('offline');
const _uid = HostOperationsFixtures.hostUid;
const _coHost = HostOperationsFixtures.coHostUid;
const _month = HostSalesMonth(2026, 11);

AsyncError<T> _failed<T>() => AsyncError<T>(_offline, StackTrace.empty);

/// The owner, signed in, with the organizer read.
List<Object> _signedIn() => [
  ...hostShellCaptureOverrides(_uid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [_organizer],
    ownedOrganizers: [_organizer],
  ),
];

/// The Organizer tab in the state [tab].
List<Object> _tab(OrganizerState tab) => [
  ..._signedIn(),
  ...organizerCaptureOverrides(tab: tab),
];

Widget _tabScreen() => HostRoutedShellCapture(
  initialLocation: '/host/organizer',
  activeIndex: 4,
  child: organizerTabCapture(),
);

OrganizerState _tabState({
  bool isOwner = true,
  Set<OrganizerPermission>? can,
  OrganizerNumbers numbers = OrganizerNumbers.ready,
  bool accessPending = false,
  bool accessFailed = false,
  bool refundsUnread = false,
}) => OrganizerState(
  organizer: _organizer,
  isOwner: isOwner,
  can: can ?? OrganizerPermission.everything,
  ownerName: 'Mira',
  accessPending: accessPending,
  accessFailed: accessFailed,
  refundsUnread: refundsUnread,
  pageLive: true,
  hasLink: true,
  numbers: numbers,
  stats: numbers == OrganizerNumbers.ready
      ? organizerCaptureTab.stats
      : const [],
  payments: OrganizerConnection.ready,
  paymentsProvider: 'Razorpay',
  memberCount: 12,
  planCount: 2,
  bill: organizerBill(),
  now: organizerNow,
  whatsapp: OrganizerConnection.ready,
  agentCount: 2,
  accountName: 'Mira',
);

/// What the organizer's hosts can do, still waiting or refused.
List<Object> _access(
  AsyncValue<OrganizerAccess> access, {
  AgentConnectionsRepository? agents,
}) => [
  ..._signedIn(),
  watchOrganizerAccessProvider(_id).overrideWithValue(access),
  agentConnectionsRepositoryProvider.overrideWithValue(agents ?? _Agents()),
];

/// The signed-in person as a host rather than the owner.
List<Object> _asHost({
  Set<OrganizerPermission> can = OrganizerPermission.eventsPick,
}) {
  final organizer = _organizer.copyWith(
    ownerUserId: _coHost,
    hostUserId: _coHost,
  );
  return [
    ...hostShellCaptureOverrides(_uid),
    ...hostOperationsProviderOverrides(
      hostedOrganizers: [organizer],
      ownedOrganizers: const [],
    ),
    watchOrganizerAccessProvider(_id).overrideWithValue(
      AsyncData(
        OrganizerAccess(
          hosts: {
            _uid: [for (final permission in can) permission.name],
          },
          agentLimits: const {_uid: []},
        ),
      ),
    ),
    agentConnectionsRepositoryProvider.overrideWithValue(_Agents()),
  ];
}

Widget _hostAccess([String hostId = _coHost]) =>
    OrganizerHostAccessScreen(organizerId: _id, hostId: hostId);

Widget _hostAgents() =>
    OrganizerHostAgentsScreen(organizerId: _id, hostId: _coHost);

Widget _agentsScreen() => OrganizerAgentsScreen(initialOrganizerId: _id);

Widget _activity() =>
    OrganizerAgentActivityScreen(connectionId: 'mine', initialOrganizerId: _id);

final _connected = AgentConnection(
  id: 'mine',
  agentName: 'Example Agent',
  memberName: 'Mira',
  mine: true,
  scopeTitles: const ['See your events', 'See your people'],
  connectedAt: DateTime(2026, 12, 12),
  lastActiveAt: DateTime(2026, 12, 20),
);

class _Agents extends Fake implements AgentConnectionsRepository {
  _Agents({this.connected = const [], this.waits = false, this.fails = false});

  final List<AgentConnection> connected;
  final bool waits;
  final bool fails;

  Future<T> _answer<T>(T value) => waits
      ? Completer<T>().future
      : fails
      ? Future.error(_offline)
      : Future.value(value);

  @override
  Future<List<AgentConnection>> list(String organizerId) => _answer(connected);

  @override
  Future<List<AgentApproval>> approvals() async => const [];

  @override
  Future<AgentActivityLog> activity({
    required String organizerId,
    required String connectionId,
    String? cursor,
  }) => _answer(
    const AgentActivityLog(
      entries: [],
      peopleToday: 0,
      filesToday: 0,
      nextCursor: null,
    ),
  );
}

/// November's sales, with one part waiting, refused or empty.
List<Object> _sales({
  required AsyncValue<HostSalesPage> page,
  HostSalesFilter filter = HostSalesFilter.all,
}) {
  final all = AsyncData(
    HostSalesPage(
      sales: [
        HostSale(
          paymentId: 'pay_1',
          purpose: HostSalePurpose.publicEvent,
          capturedAt: DateTime(2026, 11, 5, 18, 30),
          currency: 'INR',
          amountMinor: 120000,
          refundedMinor: 0,
          providerFeeMinor: 2832,
          netMinor: 117168,
          placeCount: 2,
          status: HostSaleStatus.paid,
          eventId: 'supper',
          itemName: 'Long Table Supper',
          guestName: 'Asha Verma',
          providerPaymentId: 'pay_capture',
        ),
      ],
      hasMore: false,
    ),
  );
  return [
    ..._signedIn(),
    organizerCaptureRefunds(const []),
    hostHasSalesProvider(_id).overrideWithValue(const AsyncData(true)),
    for (final part in HostSalesFilter.values)
      hostSalesPageProvider(
        organizerId: _id,
        month: _month,
        filter: part,
        limit: HostSalesRepository.pageSize,
      ).overrideWithValue(part == filter ? page : all),
    hostMembershipSalesProvider(
      organizerId: _id,
      month: _month,
    ).overrideWithValue(const AsyncData(<HostMembershipSales>[])),
    for (final (index, month) in _month.trailing(6).indexed)
      hostSalesSummaryProvider(
        organizerId: _id,
        month: month,
      ).overrideWithValue(
        AsyncData(
          month == _month && page.value != null && filter == HostSalesFilter.all
              ? emptyHostSales(month)
              : HostSalesSummary(
                  month: month,
                  paymentCount: 40 + index,
                  placeCount: 62 + index,
                  amountMinor: 3850000 + index * 450000,
                  refundedMinor: 0,
                  providerFeeMinor: 90860 + index * 10620,
                ),
        ),
      ),
  ];
}

/// Moves the page down to its payments.
Future<void> _toPayments(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const ValueKey<String>('host-sales-screen')),
    const Offset(0, -600),
  );
  await pumpFeatureUi(tester);
}

Widget _salesScreen() => HostSalesScreen(organizerId: _id, now: organizerNow);

List<Object> _journey(AsyncValue<List<OrganizerJourney>> journeys) => [
  ..._signedIn(),
  organizerJourneysProvider(_id).overrideWithValue(journeys),
];

/// The page beside the editor on a wide window.
List<Object> _preview(AsyncValue<OrganizerPage?> page) => [
  ..._signedIn(),
  ...organizerCaptureOverrides(),
  organizerPagePreviewProvider(_id).overrideWithValue(page),
];

Widget _editor() => OrganizerPageEditScreen(initialOrganizerId: _id);

/// The owner's plan, waiting or refused, over bills that were read.
List<Object> _plan(AsyncValue<HostOrganizerBillingStatus> status) => [
  ..._signedIn(),
  hostOrganizerBillsProvider(
    _id,
  ).overrideWithValue(AsyncData([organizerBill()])),
  hostOrganizerBillingStatusProvider(_id).overrideWithValue(status),
];

/// An owner nobody hosts with.
List<Object> _alone() {
  final organizer = _organizer.copyWith(
    hostUserIds: const [_uid],
    hostProfiles: [
      for (final host in _organizer.hostProfiles)
        if (host.uid == _uid) host,
    ],
  );
  return [
    ...hostShellCaptureOverrides(_uid),
    ...hostOperationsProviderOverrides(
      hostedOrganizers: [organizer],
      ownedOrganizers: [organizer],
    ),
    watchOrganizerAccessProvider(
      _id,
    ).overrideWithValue(const AsyncData(OrganizerAccess())),
  ];
}

final _profile = HostProfile(
  uid: _uid,
  displayName: 'Mira',
  roleTitle: 'Quizmaster',
  bio: 'Runs the Tuesday quiz and the summer pub crawl.',
  status: HostProfileStatus.active,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

/// Memberships before they are turned on, with the payment account connected.
class _Memberships extends HostMembershipsController {
  @override
  Future<HostMembershipsState> build(String organizerId) async =>
      const HostMembershipsState(
        program: HostMembershipProgramView(
          enabled: false,
          testMode: false,
          billingPause: HostMembershipBillingPauseState.active,
          memberCount: 0,
          routeAccountReady: true,
          feeConfigured: true,
          exists: false,
          paymentMode: HostMembershipPaymentMode.hostCollected,
        ),
        plans: [],
      );
}

class _Addresses extends Fake implements OrganizerWebAddressRepository {
  _Addresses(this._standing);

  final Future<WebAddressStanding> Function() _standing;

  @override
  Future<WebAddressStanding> read(String organizerId) => _standing();
}

List<Object> _address(Future<WebAddressStanding> Function() standing) => [
  ..._signedIn(),
  organizerWebAddressRepositoryProvider.overrideWithValue(_Addresses(standing)),
];

/// Thirty days in which nobody booked.
HostAnalyticsReport _quietReport() {
  final source = hostInsightsReport();
  return HostAnalyticsReport(
    generatedAt: source.generatedAt,
    timezone: source.timezone,
    summaryCards: const [],
    trend: const [],
    topEvents: const [],
    reviewSummary: source.reviewSummary,
    discoverySummary: source.discoverySummary,
    dataQuality: const [],
  );
}

class _Photos extends Fake implements EventHostPhotosRepository {
  _Photos({this.fails = false, this.waits = false});

  final bool fails;
  final bool waits;

  @override
  Future<EventHostPhotoAlbum> listPhotos(String eventId) => waits
      ? Completer<EventHostPhotoAlbum>().future
      : fails
      ? Future.error(_offline)
      : Future.value(
          EventHostPhotoAlbum(
            eventId: eventId,
            organizerName: 'Lantern Lane Social',
            access: EventHostPhotoAccess.host,
            maxPhotos: 20,
            photos: const [],
            open: true,
            urlsExpireAt: DateTime(2100),
            guestPhotos: true,
          ),
        );

  @override
  Future<EventPhotosReadyNotice> photosReady(
    String eventId, {
    required bool send,
  }) async => const EventPhotosReadyNotice(available: false);
}

/// The report of one past event, with its reviews and photos as given.
List<Object> _report({
  List<Review>? reviews = const [],
  bool reviewsFailed = false,
  bool numbersFailed = false,
  _Photos? photos,
}) => [
  ..._signedIn(),
  hostEventReportControllerProvider.overrideWith(
    (ref, request) => HostEventReportState(
      status: HostEventReportStatus.content,
      event: request.event,
      booked: 24,
      came: 22,
      newFaces: 9,
      ticketSalesMinor: numbersFailed ? null : 1297400,
      currencyCode: 'INR',
      payments: numbersFailed ? null : 24,
      ratingCount: reviews?.length,
      reviews: reviews,
      reviewsFailed: reviewsFailed,
      numbersFailed: numbersFailed,
    ),
  ),
  eventHostPhotosRepositoryProvider.overrideWithValue(photos ?? _Photos()),
];

Widget _reportScreen() => HostEventReportScreen(
  organizer: _organizer,
  event: marketingHostReportEvent,
  now: marketingHostReportEvent.endTime.add(const Duration(days: 1)),
);

final organizerStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_organizer_access_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _tab(
      _tabState(
        isOwner: false,
        can: const {},
        numbers: OrganizerNumbers.hidden,
        accessPending: true,
      ),
    ),
    builder: (context) => _tabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_access_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _tab(
      _tabState(
        isOwner: false,
        can: OrganizerPermission.beforePermissions,
        numbers: OrganizerNumbers.hidden,
        accessFailed: true,
      ),
    ),
    builder: (context) => _tabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_numbers_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _tab(_tabState(numbers: OrganizerNumbers.loading)),
    builder: (context) => _tabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_refunds_row_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _tab(_tabState(refundsUnread: true)),
    builder: (context) => _tabScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_access_locked',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _asHost(),
    builder: (context) => _hostAccess(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_access_gone',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(
        OrganizerAccess(
          hosts: {
            _coHost: ['events', 'door'],
          },
        ),
      ),
    ),
    builder: (context) => _hostAccess('someone-gone'),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_access_loading',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(const AsyncLoading()),
    builder: (context) => _hostAccess(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_access_error',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(_failed()),
    builder: (context) => _hostAccess(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_team_alone',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _alone(),
    builder: (context) => OrganizerTeamScreen(organizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_team_access_error',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(_failed()),
    builder: (context) => OrganizerTeamScreen(organizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_profile_preview_none',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _signedIn(),
    builder: (context) =>
        HostProfilePreviewScreen(profile: _profile, organizers: const []),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agents_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(OrganizerAccess()),
      agents: _Agents(waits: true),
    ),
    builder: (context) => _agentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agents_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(OrganizerAccess()),
      agents: _Agents(fails: true),
    ),
    builder: (context) => _agentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agents_limits_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      _failed(),
      agents: _Agents(connected: [_connected]),
    ),
    builder: (context) => _agentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agents_off',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _asHost(),
    builder: (context) => _agentsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_agents_none',
    routeIds: const <String>['hostOrganizerHostAgentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(
        OrganizerAccess(
          hosts: {
            _coHost: ['events', 'door'],
          },
        ),
      ),
    ),
    builder: (context) => _hostAgents(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_agents_loading',
    routeIds: const <String>['hostOrganizerHostAgentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(const AsyncLoading()),
    builder: (context) => _hostAgents(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_agents_error',
    routeIds: const <String>['hostOrganizerHostAgentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(_failed()),
    builder: (context) => _hostAgents(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_agents_list_error',
    routeIds: const <String>['hostOrganizerHostAgentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(
        OrganizerAccess(
          hosts: {
            _coHost: ['events', 'door'],
          },
        ),
      ),
      agents: _Agents(fails: true),
    ),
    builder: (context) => _hostAgents(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agent_activity_empty',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(OrganizerAccess()),
      agents: _Agents(connected: [_connected]),
    ),
    builder: (context) => _activity(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agent_activity_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(OrganizerAccess()),
      agents: _Agents(waits: true),
    ),
    builder: (context) => _activity(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agent_activity_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      const AsyncData(OrganizerAccess()),
      agents: _Agents(fails: true),
    ),
    builder: (context) => _activity(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_bill_plan_loading',
    routeIds: const <String>['hostOrganizerBillScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(const AsyncLoading()),
    builder: (context) =>
        OrganizerBillScreen(organizerId: _id, now: organizerNow),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_bill_plan_error',
    routeIds: const <String>['hostOrganizerBillScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(_failed()),
    builder: (context) =>
        OrganizerBillScreen(organizerId: _id, now: organizerNow),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_month_none',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sales(
      page: const AsyncData(HostSalesPage(sales: [], hasMore: false)),
    ),
    builder: (context) => _salesScreen(),
    drive: _toPayments,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_refunds_none',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sales(
      filter: HostSalesFilter.refunds,
      page: const AsyncData(HostSalesPage(sales: [], hasMore: false)),
    ),
    builder: (context) => _salesScreen(),
    drive: (tester) async {
      await _toPayments(tester);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('host-sales-filter')),
          matching: find.text('Refunds'),
        ),
      );
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_payments_error',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sales(page: _failed()),
    builder: (context) => _salesScreen(),
    drive: _toPayments,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_help_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _signedIn(),
    builder: (context) {
      AppConfig.overrideLegalUrlDefinesForTesting(const {});
      addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
      return OrganizerHelpScreen(initialOrganizerId: _id);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_journey_empty',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _journey(const AsyncData([])),
    builder: (context) => OrganizerJourneyScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_journey_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _journey(const AsyncLoading()),
    builder: (context) => OrganizerJourneyScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_journey_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _journey(_failed()),
    builder: (context) => OrganizerJourneyScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_preview_empty',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _preview(const AsyncData(null)),
    builder: (context) => _editor(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_preview_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _preview(const AsyncLoading()),
    builder: (context) => _editor(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_preview_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _preview(_failed()),
    builder: (context) => _editor(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_web_address_locked',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _address(
      () async => const WebAddressStanding(available: false, canManage: false),
    ),
    builder: (context) => OrganizerWebAddressScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_web_address_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _address(() => Completer<WebAddressStanding>().future),
    builder: (context) => OrganizerWebAddressScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_web_address_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _address(() => Future.error(_offline)),
    builder: (context) => OrganizerWebAddressScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tracking_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      hostTrackingSettingsProvider(_id).overrideWithValue(const AsyncLoading()),
    ],
    builder: (context) => HostTrackingSettingsScreen(organizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tracking_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      hostTrackingSettingsProvider(_id).overrideWithValue(_failed()),
    ],
    builder: (context) => HostTrackingSettingsScreen(organizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_insights_no_organizer',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ...hostShellCaptureOverrides(_uid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: const [],
        ownedOrganizers: const [],
      ),
    ],
    builder: (context) => const HostInsightsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_insights_no_bookings',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ...hostShellCaptureOverrides(_uid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [_organizer],
        ownedOrganizers: [_organizer],
        analyticsRepository: HostFixtureAnalyticsRepository(
          report: _quietReport(),
        ),
      ),
    ],
    builder: (context) => HostInsightsScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_event_report_parts_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _report(),
    builder: (context) => _reportScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_report_parts_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _report(reviews: null, photos: _Photos(waits: true)),
    builder: (context) => _reportScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_report_parts_error',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _report(
      reviews: null,
      reviewsFailed: true,
      numbersFailed: true,
      photos: _Photos(fails: true),
    ),
    builder: (context) => _reportScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_memberships_off',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      hostMembershipsControllerProvider(_id).overrideWith(_Memberships.new),
    ],
    builder: (context) => OrganizerMembershipsScreen(organizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_payments_off',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(setup: razorpaySetup(connected: false)),
        ),
      ),
    ],
    builder: (context) => organizerPaymentsCapture(),
  ),
];
