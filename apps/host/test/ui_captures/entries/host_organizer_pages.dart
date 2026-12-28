// The organizer's own settings pages and the first-run choice: WhatsApp,
// event defaults, live guide, event policy, sales, audience, "How will you
// host?" and the startup wait before it. Each capture draws the route's own screen.

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_crm_summary.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_screen.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/onboarding/host_start_screen.dart';
import 'package:catch_host_app/organizer/audience_screen.dart';
import 'package:catch_host_app/organizer/event_policy_screen.dart';
import 'package:catch_host_app/organizer/live_guide_screen.dart';
import 'package:catch_host_app/organizer/messaging_screen.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/sales_screen.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/frame/routing/route_loading_screen.dart';
import 'package:catch_pages/startup/splash_screen.dart';
import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_captures.dart';
import '../shared/host_routed_shell_capture.dart';

final _organizer = organizerCaptureOrganizer.copyWith(
  name: 'Sea Face Social and Supper Society of South Mumbai',
);
final _organizerId = _organizer.id;

/// The signed-in owner of [_organizer]; [events] is what it has run.
List<Object> _signedIn({List<Event> events = const []}) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [_organizer],
    ownedOrganizers: [_organizer],
    organizerEvents: {_organizerId: AsyncData(events)},
  ),
];

/// A settings page whose organizer has not arrived, or could not be read.
List<Object> _scope({Object? error}) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  hostOrganizerScopeProvider(organizerId: _organizerId).overrideWithValue((
    scope: null,
    gap: error == null
        ? HostOrganizerScopeGap.loading
        : HostOrganizerScopeGap.organizersError,
    error: error,
  )),
];

// ---- WhatsApp -------------------------------------------------------------

HostMessagingSetup _setup({required bool connected}) => HostMessagingSetup(
  organizerId: _organizerId,
  providerConfigured: true,
  embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
    appId: 'app-id',
    configId: 'config-id',
    graphVersion: 'v24.0',
  ),
  connection: !connected
      ? null
      : const HostWhatsappConnection(
          connectionId: 'connection-1',
          status: 'active',
          displayPhoneNumber: '+91 98200 00000',
          verifiedName: 'Sea Face Social and Supper Society',
          qualityRating: 'GREEN',
          messagingLimitTier: 'TIER_1K',
          templateSyncStatus: 'ready',
          webhookStatus: 'healthy',
          testStatus: 'verified',
          revision: 1,
        ),
  templates: [
    if (connected)
      for (final (index, (name, status)) in const [
        ('event_invite', 'APPROVED'),
        ('event_reminder_day_before_with_venue_directions', 'APPROVED'),
        ('waitlist_place_open', 'APPROVED'),
        ('thank_you_after_the_night', 'PENDING'),
        ('season_pass_renewal', 'REJECTED'),
        ('venue_changed', 'APPROVED'),
      ].indexed)
        HostWhatsappTemplate(
          templateId: 'template-$index',
          name: name,
          language: 'en',
          category: index.isEven ? 'MARKETING' : 'UTILITY',
          status: status,
          variableNames: const ['name', 'event'],
          hasMediaHeader: false,
          buttonKinds: const [],
        ),
  ],
);

List<Object> _messaging(AsyncValue<HostMessagingSetup> setup) => [
  ..._signedIn(),
  hostMessagingSetupProvider(_organizerId).overrideWithValue(setup),
];

// ---- Event defaults -------------------------------------------------------

List<Object> _defaults(HostEventDefaultsState state) => [
  ..._signedIn(),
  hostEventDefaultsControllerProvider(_organizerId).overrideWithValue(state),
];

const _defaultsReady = HostEventDefaultsState(
  status: HostEventDefaultsStatus.ready,
  preferences: ManagerEventSetupPreferences(
    timezone: 'Asia/Kolkata',
    usualDurationMinutes: 180,
    offerValidityMinutes: 1440,
    collectionPreference: EventCollectionPreference.reusablePage,
    currency: 'INR',
    offerMessageTemplate:
        'Your place is held for a day. Reply here if you need longer, and '
        'tell us about anything you cannot eat.',
    paymentInstructions: 'Pay on the page, then show the receipt at the door.',
    bookingMode: 'open',
    startingPriceMinor: 149900,
    places: 220,
    waitlistEnabled: true,
  ),
  collectionMethods: OrganizerCollectionMethods(
    paymentLink: PaymentLink.on('https://pay.example.com/sea-face'),
    cashEnabled: true,
  ),
);

// ---- Sales ----------------------------------------------------------------

final _salesNow = DateTime(2026, 12, 20, 11);
const _december = HostSalesMonth(2026, 12);

HostSale _sale(int index, String guest, String item, int amountMinor) {
  final status = switch (index % 5) {
    3 => HostSaleStatus.partRefunded,
    4 => HostSaleStatus.refunded,
    _ => HostSaleStatus.paid,
  };
  final refunded = switch (status) {
    HostSaleStatus.partRefunded => amountMinor ~/ 2,
    HostSaleStatus.refunded => amountMinor,
    _ => 0,
  };
  final fee = (amountMinor * 236 / 10000).round();
  return HostSale(
    paymentId: 'sale-$index',
    purpose: HostSalePurpose.publicEvent,
    capturedAt: DateTime(2026, 12, 19 - index, 18, 30),
    currency: 'INR',
    amountMinor: amountMinor,
    refundedMinor: refunded,
    providerFeeMinor: fee,
    netMinor: amountMinor - refunded - fee,
    placeCount: 1 + index % 4,
    status: status,
    eventId: 'event-$index',
    itemName: item,
    guestName: guest,
    providerPaymentId: 'pay_capture_$index',
  );
}

final _sales = [
  for (final (index, (guest, item, amount)) in const [
    (
      'Lakshmi Venkataraman Subramaniam',
      'The Long Monsoon Trivia Championship and Late Supper',
      1249900,
    ),
    ('Kabir Rao', 'Supper club', 250000),
    ('Meera Iyer', 'Sunday run and breakfast', 60000),
    ('Dev Patel', 'Long Table Supper', 499800),
    ('Asha Verma', 'Clay and Coffee', 120000),
    ('Neel Verma', 'Salt Air Social Run', 45000),
    ('Tara Bhattacharya', 'Long Table Supper', 249900),
    ('Zoya Merchant', 'Clay and Coffee', 120000),
  ].indexed)
    _sale(index, guest, item, amount),
];

/// The sales page and each month's totals. A null [page] is a month with no
/// payment in it.
final _refundsToMake = [
  OrganizerRefund(
    source: OrganizerRefundSource.publicEvent,
    paymentId: 'pp_${'1' * 32}',
    amountMinor: 150000,
    currency: 'INR',
    dueSince: _salesNow.subtract(const Duration(days: 3, hours: 2)),
  ),
  OrganizerRefund(
    source: OrganizerRefundSource.offer,
    paymentId: 'ep_${'2' * 32}',
    amountMinor: 80000,
    currency: 'INR',
    dueSince: _salesNow.subtract(const Duration(hours: 5)),
  ),
];

List<Object> _salesReads(
  AsyncValue<HostSalesPage> page, {
  bool sold = true,
  List<OrganizerRefund> refunds = const [],
}) => [
  ..._signedIn(),
  organizerCaptureRefunds(refunds),
  hostSalesPageProvider(
    organizerId: _organizerId,
    month: _december,
    filter: HostSalesFilter.all,
    limit: HostSalesRepository.pageSize,
  ).overrideWithValue(page),
  hostMembershipSalesProvider(
    organizerId: _organizerId,
    month: _december,
  ).overrideWithValue(
    page is AsyncData<HostSalesPage>
        ? AsyncData([
            if (sold)
              const HostMembershipSales(
                month: _december,
                currency: 'INR',
                paymentCount: 64,
                paidMinor: 3193600,
                receivedMinor: 3193600,
              ),
          ])
        : page is AsyncError<HostSalesPage>
        ? AsyncError<List<HostMembershipSales>>(page.error, page.stackTrace)
        : const AsyncLoading<List<HostMembershipSales>>(),
  ),
  for (final (index, month) in _december.trailing(6).indexed)
    hostSalesSummaryProvider(
      organizerId: _organizerId,
      month: month,
    ).overrideWithValue(
      page is AsyncData<HostSalesPage>
          ? AsyncData(
              HostSalesSummary(
                month: month,
                paymentCount: sold ? 210 + index * 34 : 0,
                placeCount: sold ? 384 + index * 52 : 0,
                amountMinor: sold ? 38500000 + index * 4500000 : 0,
                refundedMinor: sold ? 960000 : 0,
                providerFeeMinor: sold ? 908600 + index * 106200 : 0,
              ),
            )
          : page is AsyncError<HostSalesPage>
          ? AsyncError<HostSalesSummary>(page.error, page.stackTrace)
          : const AsyncLoading<HostSalesSummary>(),
    ),
];

// ---- Audience -------------------------------------------------------------

List<Object> _audience(AsyncValue<HostCrmSummary> summary) => [
  ..._signedIn(
    events: [
      HostOperationsFixtures.upcomingEvent,
      HostOperationsFixtures.privateEvent,
    ],
  ),
  hostCrmSummaryProvider(_organizerId).overrideWithValue(summary),
];

HostCrmSummary _crm({required bool people}) => HostCrmSummary(
  organizerId: _organizerId,
  contactCount: people ? 1284 : 0,
  pastAttendeeCount: people ? 962 : 0,
  repeatAttendeeCount: people ? 418 : 0,
  linkedAccountCount: people ? 733 : 0,
  importedContactCount: people ? 551 : 0,
  whatsappOptInCount: people ? 640 : 0,
  smsOptInCount: people ? 212 : 0,
  truncated: false,
  inAppReadiness: HostCrmChannelReadiness.currentEventOnly,
  whatsappReadiness: HostCrmChannelReadiness.providerSetupRequired,
  smsReadiness: HostCrmChannelReadiness.providerAndDltSetupRequired,
);

// ---- How will you host? ---------------------------------------------------

const _startUid = 'capture-new-host';

List<Object> _start() => [
  myProgramStaffInvitesProvider.overrideWithValue(const AsyncData([])),
  ...hostShellCaptureOverrides(_startUid),
  uidProvider.overrideWithValue(const AsyncData<String?>(_startUid)),
  hostSignedInPhoneProvider.overrideWithValue('+91 98200 00000'),
  hostOperableOrganizersProvider(
    _startUid,
  ).overrideWithValue(const AsyncData(<Organizer>[])),
  hostWorkAssignmentsProvider.overrideWithValue(
    const AsyncData(
      HostWorkAssignments(assignments: [], shellEntry: HostWorkShellEntry.none),
    ),
  ),
];

Future<void> _openJoinTeam(WidgetTester tester) async {
  await tester.tap(find.text('Join a team'));
  await pumpFeatureUi(tester);
}

// ---- Startup --------------------------------------------------------------

/// Startup before sign-in is known, or with it known and the route pending.
List<Object> _startup({required bool signInKnown}) => [
  uidProvider.overrideWithValue(
    signInKnown
        ? const AsyncData<String?>(HostOperationsFixtures.hostUid)
        : const AsyncLoading<String?>(),
  ),
];

final hostOrganizerPageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_organizer_messaging',
    routeIds: const <String>['hostOrganizerMessagingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messaging(AsyncData(_setup(connected: true))),
    builder: (context) => OrganizerMessagingScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_messaging_not_connected_empty',
    routeIds: const <String>['hostOrganizerMessagingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messaging(AsyncData(_setup(connected: false))),
    builder: (context) => OrganizerMessagingScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_messaging_loading',
    routeIds: const <String>['hostOrganizerMessagingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messaging(const AsyncLoading<HostMessagingSetup>()),
    builder: (context) => OrganizerMessagingScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_messaging_error',
    routeIds: const <String>['hostOrganizerMessagingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messaging(
      AsyncError<HostMessagingSetup>(
        StateError('WhatsApp settings could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => OrganizerMessagingScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_event_defaults',
    routeIds: const <String>['hostOrganizerEventDefaultsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _defaults(_defaultsReady),
    builder: (context) => HostEventDefaultsScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_event_defaults_missing_empty',
    routeIds: const <String>['hostOrganizerEventDefaultsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _defaults(
      const HostEventDefaultsState(status: HostEventDefaultsStatus.missing),
    ),
    builder: (context) => HostEventDefaultsScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_event_defaults_loading',
    routeIds: const <String>['hostOrganizerEventDefaultsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _defaults(const HostEventDefaultsState.loading()),
    builder: (context) => HostEventDefaultsScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_event_defaults_error',
    routeIds: const <String>['hostOrganizerEventDefaultsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _defaults(
      HostEventDefaultsState(
        status: HostEventDefaultsStatus.error,
        error: StateError('Defaults could not load'),
      ),
    ),
    builder: (context) => HostEventDefaultsScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_live_guide',
    routeIds: const <String>['hostOrganizerLiveGuideScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _signedIn(),
    builder: (context) => OrganizerLiveGuideScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_live_guide_loading',
    routeIds: const <String>['hostOrganizerLiveGuideScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => OrganizerLiveGuideScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_live_guide_error',
    routeIds: const <String>['hostOrganizerLiveGuideScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(error: StateError('Organizers could not load')),
    builder: (context) => OrganizerLiveGuideScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_event_policy',
    routeIds: const <String>['hostOrganizerEventPolicyScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _signedIn(),
    builder: (context) => OrganizerEventPolicyScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_event_policy_loading',
    routeIds: const <String>['hostOrganizerEventPolicyScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => OrganizerEventPolicyScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_event_policy_error',
    routeIds: const <String>['hostOrganizerEventPolicyScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(error: StateError('Organizers could not load')),
    builder: (context) => OrganizerEventPolicyScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _salesReads(
      AsyncData(HostSalesPage(sales: _sales, hasMore: true)),
    ),
    builder: (context) =>
        HostSalesScreen(organizerId: _organizerId, now: _salesNow),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_refunds',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _salesReads(
      AsyncData(HostSalesPage(sales: _sales, hasMore: true)),
      refunds: _refundsToMake,
    ),
    builder: (context) =>
        HostSalesScreen(organizerId: _organizerId, now: _salesNow),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_empty',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _salesReads(
      const AsyncData(HostSalesPage(sales: [], hasMore: false)),
      sold: false,
    ),
    builder: (context) =>
        HostSalesScreen(organizerId: _organizerId, now: _salesNow),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_loading',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _salesReads(const AsyncLoading<HostSalesPage>()),
    builder: (context) =>
        HostSalesScreen(organizerId: _organizerId, now: _salesNow),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_error',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _salesReads(
      AsyncError<HostSalesPage>(
        StateError('Sales could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        HostSalesScreen(organizerId: _organizerId, now: _salesNow),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_audience',
    routeIds: const <String>['hostOrganizerAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _audience(AsyncData(_crm(people: true))),
    builder: (context) => OrganizerAudienceScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_audience_empty',
    routeIds: const <String>['hostOrganizerAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _audience(AsyncData(_crm(people: false))),
    builder: (context) => OrganizerAudienceScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_audience_loading',
    routeIds: const <String>['hostOrganizerAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _audience(const AsyncLoading<HostCrmSummary>()),
    builder: (context) => OrganizerAudienceScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_audience_error',
    routeIds: const <String>['hostOrganizerAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _audience(
      AsyncError<HostCrmSummary>(
        StateError('Audience could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => OrganizerAudienceScreen(organizerId: _organizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_start',
    routeIds: const <String>['hostStartScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _start(),
    builder: (context) => const HostStartScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_start_join_team',
    routeIds: const <String>['hostStartScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _start(),
    drive: _openJoinTeam,
    builder: (context) => const HostStartScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_startup_loading',
    routeIds: const <String>['loadingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _startup(signInKnown: false),
    precache: const [
      AssetImage(SplashScreen.hostLightIconAsset),
      AssetImage(SplashScreen.hostDarkIconAsset),
    ],
    builder: (context) => const RouteLoadingScreen(isHostApp: true),
  ),
  ScreenCaptureEntry(
    id: 'host_startup_route_loading',
    routeIds: const <String>['loadingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _startup(signInKnown: true),
    builder: (context) => const RouteLoadingScreen(isHostApp: true),
  ),
];
