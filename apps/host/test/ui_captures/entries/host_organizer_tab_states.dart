// The Organizer tab in each state a host meets, the screens its rows open
// (Plan and bill, Help, Your page so far), and what someone sees who
// may not use a screen.

import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_host_app/organizer/bill_screen.dart';
import 'package:catch_host_app/organizer/help_screen.dart';
import 'package:catch_host_app/organizer/journey_screen.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/organizer/page_notes_screen.dart';
import 'package:catch_host_app/organizer/sales_screen.dart';
import 'package:catch_host_app/organizer/web_address_screen.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/data/organizer_journey_repository.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_journey.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_captures.dart';
import '../../support/organizer/organizer_fixtures.dart';
import '../shared/host_routed_shell_capture.dart';

final _organizer = organizerCaptureOrganizer;
final _id = _organizer.id;

List<Object> _with({
  OrganizerState? tab,
  List<OrganizerRefund> refunds = const [],
  OrganizerConnection payments = OrganizerConnection.ready,
  HostMessagingSetup? whatsapp,
  List<HostAttentionItem> setup = const [],
  DateTime? now,
}) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [_organizer],
    ownedOrganizers: [_organizer],
  ),
  ...organizerCaptureOverrides(
    tab: tab,
    refunds: refunds,
    payments: payments,
    whatsapp: whatsapp,
    setup: setup,
    now: now,
  ),
];

/// The signed-in person as a host who can do only [can].
List<Object> _asHost(Set<OrganizerPermission> can) => [
  ..._with(),
  organizerMemberProvider(
    OrganizerTabRequest(
      organizer: _organizer,
      uid: HostOperationsFixtures.hostUid,
    ),
  ).overrideWithValue(
    OrganizerMember(isOwner: false, can: can, ownerName: 'Mira'),
  ),
];

Widget _tab() => HostRoutedShellCapture(
  initialLocation: '/host/organizer',
  activeIndex: 4,
  child: organizerTabCapture(),
);

final _owner = organizerCaptureTab;

OrganizerState _new({required bool started}) => OrganizerState(
  organizer: _organizer,
  isOwner: true,
  can: OrganizerPermission.everything,
  ownerName: 'Mira',
  pageStep: started ? OrganizerPageStep.pictures : OrganizerPageStep.words,
  pageStarted: started,
  numbers: OrganizerNumbers.none,
  payments: OrganizerConnection.missing,
  paymentsProvider: 'Razorpay',
  nothingSold: true,
  memberCount: 0,
  planCount: 0,
  trial: const HostTrialStatus(
    state: HostTrialState.notStarted,
    startsAt: null,
    endsAt: null,
    daysLeft: null,
  ),
  whatsapp: OrganizerConnection.missing,
  agentCount: 0,
  accountName: 'Mira',
);

OrganizerState _hostWith(Set<OrganizerPermission> can) => OrganizerState(
  organizer: _organizer,
  isOwner: false,
  can: can,
  ownerName: 'Mira',
  pageLive: true,
  hasLink: true,
  numbers: can.contains(OrganizerPermission.events)
      ? OrganizerNumbers.ready
      : OrganizerNumbers.hidden,
  stats: [
    for (final stat in _owner.stats)
      if (stat.kind != OrganizerStatKind.ticketSales) stat,
  ],
  whatsapp: OrganizerConnection.ready,
  agentCount: 1,
  accountName: 'Rishi',
);

final _toDo = OrganizerState(
  organizer: _organizer,
  isOwner: true,
  can: OrganizerPermission.everything,
  ownerName: 'Mira',
  pageLive: true,
  hasLink: true,
  numbers: OrganizerNumbers.failed,
  payments: OrganizerConnection.broken,
  paymentsProvider: 'Razorpay',
  memberCount: 12,
  planCount: 2,
  whatsapp: OrganizerConnection.unfinished,
  agentCount: 0,
  accountName: 'Mira',
);

/// The day after October's bill was due, with two refunds to make, payments
/// that stopped and a number that still waits for its card.
final _toDoNow = DateTime(2026, 11, 20, 15);

List<Object> _withToDos() => _with(
  tab: _toDo,
  now: _toDoNow,
  payments: OrganizerConnection.broken,
  refunds: [
    for (final (id, amountMinor, days) in const [
      ('first', 120000, 4),
      ('second', 60000, 0),
    ])
      OrganizerRefund(
        source: OrganizerRefundSource.publicEvent,
        paymentId: id,
        amountMinor: amountMinor,
        currency: 'INR',
        dueSince: _toDoNow.subtract(Duration(days: days, hours: 2)),
      ),
  ],
  whatsapp: HostMessagingSetup(
    organizerId: _id,
    providerConfigured: true,
    embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
      appId: 'app-id',
      configId: 'config-id',
      graphVersion: 'v24.0',
    ),
    connection: const HostWhatsappConnection(
      connectionId: 'connection-1',
      status: 'pending',
      displayPhoneNumber: '+91 98200 00000',
      verifiedName: 'Sea Face Social',
      qualityRating: null,
      messagingLimitTier: null,
      templateSyncStatus: 'ready',
      webhookStatus: 'healthy',
      testStatus: 'notRun',
      revision: 1,
    ),
    templates: const [],
  ),
);

/// The optional page step, which Today offers too.
final _pageSetup = [
  HostAttentionItem.onPhone(
    HostAttentionKind.organizerPage,
    sourceId: _id,
    dueAt: organizerNow,
  ),
];

final _journey = OrganizerJourney(
  organizerId: _id,
  organizerName: _organizer.name,
  waitingClaim: false,
  steps: [
    OrganizerJourneyStep(
      kind: OrganizerJourneyStepKind.listed,
      at: DateTime(2026, 10, 20),
      detail: null,
    ),
    OrganizerJourneyStep(
      kind: OrganizerJourneyStepKind.claimed,
      at: DateTime(2026, 11, 2),
      detail: null,
    ),
  ],
  next: OrganizerJourneyNext.runYourPage,
);

final _notes = [
  OrganizerNote(
    id: 'gate',
    text: 'We meet at the north gate, by the ticket office.',
    pinned: true,
    createdAt: DateTime(2026, 11, 2),
  ),
  OrganizerNote(
    id: 'light',
    text: 'Bring a light for the walk back.',
    pinned: false,
    createdAt: DateTime(2026, 10, 20),
  ),
];

final _webAddress = OrganizerWebAddress(
  hostname: 'www.example-events.com',
  registrableDomain: 'example-events.com',
  status: WebAddressStatus.waiting,
  generation: 1,
  problem: WebAddressProblem.ownershipMissing,
  addBy: DateTime(2027, 1, 5),
  records: const [
    WebAddressRecord(
      type: WebAddressRecordType.cname,
      name: 'www.example-events.com',
      value: 'addresses.example.net',
    ),
    WebAddressRecord(
      type: WebAddressRecordType.txt,
      name: '_domain-verify.www.example-events.com',
      value: 'domain-verification=0123456789abcdef0123456789abcdef',
    ),
  ],
);

class _WebAddresses extends Fake implements OrganizerWebAddressRepository {
  _WebAddresses(this.address);

  final OrganizerWebAddress? address;

  @override
  Future<WebAddressStanding> read(String organizerId) async =>
      WebAddressStanding(available: true, canManage: true, address: address);
}

List<Object> _withAddress(OrganizerWebAddress? address) => [
  ..._with(),
  organizerWebAddressRepositoryProvider.overrideWithValue(
    _WebAddresses(address),
  ),
];

List<Object> _withNotes(List<OrganizerNote> notes) => [
  ..._with(),
  hostOrganizerScopeProvider(organizerId: _id).overrideWithValue((
    scope: HostOrganizerScope(
      uid: HostOperationsFixtures.hostUid,
      organizer: _organizer.copyWith(notes: notes),
      organizers: [_organizer],
    ),
    gap: null,
    error: null,
  )),
];

List<Object> _withPage(
  Organizer organizer, {
  String uid = HostOperationsFixtures.hostUid,
}) => [
  ..._with(),
  hostOrganizerScopeProvider(organizerId: _id).overrideWithValue((
    scope: HostOrganizerScope(
      uid: uid,
      organizer: organizer,
      organizers: [organizer],
    ),
    gap: null,
    error: null,
  )),
  organizerMemberProvider(
    OrganizerTabRequest(organizer: organizer, uid: uid),
  ).overrideWithValue(
    OrganizerMember(
      isOwner: organizer.isOwnedBy(uid),
      can: OrganizerPermission.beforePermissions,
      ownerName: 'Mira Shah',
    ),
  ),
];

/// Opens the field named [title] after moving the page up by [scroll].
Future<void> _openField(
  WidgetTester tester,
  String title, {
  double scroll = 0,
}) async {
  if (scroll > 0) {
    await tester.drag(
      find.byKey(const ValueKey<String>('page-edit-logo')),
      Offset(0, -scroll - kDragSlopDefault),
    );
    await pumpFeatureUi(tester);
  }
  await tester.tap(find.text(title));
  await pumpFeatureUi(tester);
}

Widget _bill() => OrganizerBillScreen(organizerId: _id, now: organizerNow);

final hostOrganizerTabStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_organizer_tab_new',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(tab: _new(started: false), setup: _pageSetup),
    builder: (context) => _tab(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_page_unfinished',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(tab: _new(started: true), setup: _pageSetup),
    builder: (context) => _tab(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_to_do',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _withToDos(),
    builder: (context) => _tab(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_events_host',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(tab: _hostWith(OrganizerPermission.eventsPick)),
    builder: (context) => _tab(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_nothing_on',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(tab: _hostWith(const {})),
    builder: (context) => _tab(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_journey',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: [
      ..._with(),
      organizerJourneysProvider(
        _id,
      ).overrideWith((ref) => Stream.value([_journey])),
    ],
    builder: (context) => OrganizerJourneyScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_notes',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _withNotes(_notes),
    builder: (context) => OrganizerPageNotesScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_notes_empty',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _withNotes(const []),
    builder: (context) => OrganizerPageNotesScreen(initialOrganizerId: _id),
  ),
  // The organizer's own web address, before one is added and while its
  // settings are missing.
  ScreenCaptureEntry(
    id: 'host_organizer_web_address_new',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _withAddress(null),
    builder: (context) => OrganizerWebAddressScreen(initialOrganizerId: _id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_web_address_waiting',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _withAddress(_webAddress),
    builder: (context) => OrganizerWebAddressScreen(initialOrganizerId: _id),
  ),
  // Edit page before it can be shown, and as a host who is not the owner.
  ScreenCaptureEntry(
    id: 'host_organizer_page_edit_first',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _withPage(
      _organizer.copyWith(
        area: '',
        description: '',
        appVisibility: OrganizerAppVisibility.hidden,
        publicPage: null,
        organizerPhotos: const [],
      ),
    ),
    builder: (context) => organizerPageEditCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_edit_host',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _withPage(_organizer, uid: 'team-host'),
    builder: (context) => organizerPageEditCapture(),
  ),
  // Low on the screen, a menu opens over its field, never on it.
  ScreenCaptureEntry(
    id: 'host_organizer_page_edit_type_menu',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(),
    builder: (context) => organizerPageEditCapture(),
    includeOverlays: true,
    drive: (tester) => _openField(tester, 'Organizer type', scroll: 440),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_edit_city_menu',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(),
    builder: (context) => organizerPageEditCapture(),
    includeOverlays: true,
    drive: (tester) => _openField(tester, 'City', scroll: 330),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_help',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(),
    builder: (context) {
      // A capture runs without the environment's own links.
      AppConfig.overrideLegalUrlDefinesForTesting({
        'CATCH_HELP_URL': '${Brand.webOrigin}/help/',
        'CATCH_TERMS_URL': '${Brand.webOrigin}/terms/',
        'CATCH_PRIVACY_POLICY_URL': '${Brand.webOrigin}/privacy/',
      });
      addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
      return const OrganizerHelpScreen();
    },
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_bill',
    routeIds: const <String>['hostOrganizerBillScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _with(),
    builder: (context) => _bill(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_bill_empty',
    routeIds: const <String>['hostOrganizerBillScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: [
      ..._with(),
      hostOrganizerBillsProvider(
        _id,
      ).overrideWithValue(const AsyncData(<HostOrganizerBill>[])),
    ],
    builder: (context) => _bill(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_bill_loading',
    routeIds: const <String>['hostOrganizerBillScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._with(),
      hostOrganizerBillsProvider(
        _id,
      ).overrideWithValue(const AsyncLoading<List<HostOrganizerBill>>()),
    ],
    builder: (context) => _bill(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_bill_error',
    routeIds: const <String>['hostOrganizerBillScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: [
      ..._with(),
      hostOrganizerBillsProvider(_id).overrideWithValue(
        AsyncError<List<HostOrganizerBill>>(
          StateError('Bills could not load'),
          StackTrace.empty,
        ),
      ),
    ],
    builder: (context) => _bill(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_bill_locked',
    routeIds: const <String>['hostOrganizerBillScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _asHost(OrganizerPermission.eventsPick),
    builder: (context) => _bill(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_sales_locked',
    routeIds: const <String>['hostOrganizerSalesScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _asHost(OrganizerPermission.eventsPick),
    builder: (context) => HostSalesScreen(organizerId: _id, now: organizerNow),
  ),
  ScreenCaptureEntry(
    id: 'host_people_locked',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _asHost(OrganizerPermission.doorPick),
    builder: (context) => const HostRoutedShellCapture(
      initialLocation: '/host/audience',
      activeIndex: 2,
      child: HostPeopleScreen(),
    ),
  ),
];
