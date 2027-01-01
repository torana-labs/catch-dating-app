import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_host_app/today/host_todos.dart';
import 'package:catch_insights/data/host_attention_repository.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_attention_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/data/organizer_refunds_repository.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

final _organizer = buildOrganizer(id: 'org-1', ownerUserId: 'host-1');
final _who = OrganizerTabRequest(organizer: _organizer, uid: 'host-1');

final _approval = AgentApproval(
  id: 'ap_1',
  organizerId: 'org-1',
  agentName: 'Example Agent',
  headline: 'Update to 38 guests of Harbor Night Run',
  lines: const [],
  previewHash: 'hash-1',
  askedAt: todayNow,
  approveBy: todayNow.add(const Duration(days: 1)),
);

OrganizerRefund _refund(
  int amountMinor, {
  String currency = 'INR',
  int days = 0,
}) => OrganizerRefund(
  source: OrganizerRefundSource.publicEvent,
  paymentId: '$currency-$amountMinor',
  amountMinor: amountMinor,
  currency: currency,
  dueSince: todayNow.subtract(Duration(days: days, hours: 2)),
);

/// A number Meta connected that still waits for the host's card.
HostMessagingSetup _whatsapp({String test = 'notRun', bool approved = true}) =>
    HostMessagingSetup(
      organizerId: 'org-1',
      providerConfigured: true,
      embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
        appId: 'app',
        configId: 'config',
        graphVersion: 'v24.0',
      ),
      connection: HostWhatsappConnection(
        connectionId: 'connection-1',
        status: 'pending',
        displayPhoneNumber: null,
        verifiedName: null,
        qualityRating: null,
        messagingLimitTier: null,
        templateSyncStatus: 'ready',
        webhookStatus: 'healthy',
        testStatus: test,
        revision: 1,
      ),
      templates: [
        HostWhatsappTemplate(
          templateId: 't',
          name: 'invite',
          language: 'en',
          category: 'UTILITY',
          status: approved ? 'APPROVED' : 'PENDING',
          variableNames: const [],
          hasMediaHeader: false,
          buttonKinds: const [],
        ),
      ],
    );

WebAddressStanding _address(WebAddressStatus status) => WebAddressStanding(
  available: true,
  canManage: true,
  address: OrganizerWebAddress(
    hostname: 'www.example-events.com',
    registrableDomain: 'example-events.com',
    status: status,
    generation: 1,
    records: const [],
  ),
);

/// Every read behind the list, answered; each test changes the ones it is
/// about.
class _Reads {
  OrganizerMember member = OrganizerMember(
    isOwner: true,
    can: OrganizerPermission.everything,
    ownerName: 'Meher',
  );
  Future<List<OrganizerRefund>> Function() refunds = () async => const [];
  List<HostOrganizerBill> bills = const [];
  List<AgentApproval> approvals = const [];
  OrganizerConnection? payments = OrganizerConnection.ready;
  AsyncValue<HostMessagingSetup> whatsapp = const AsyncLoading();
  AsyncValue<WebAddressStanding> address = const AsyncData(
    WebAddressStanding(available: false, canManage: false),
  );
  List<HostAttentionItem> server = const [];
  List<HostAttentionItem> setup = const [];

  Future<HostTodos> todos(WidgetTester tester) async {
    late HostTodos todos;
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          uidProvider.overrideWithValue(const AsyncData('host-1')),
          organizerMemberProvider(_who).overrideWithValue(member),
          organizerRefundsRepositoryProvider.overrideWithValue(
            _Refunds(refunds),
          ),
          hostOrganizerBillsProvider(
            'org-1',
          ).overrideWithValue(AsyncData(bills)),
          agentApprovalsProvider.overrideWith(
            (ref, session) async => approvals,
          ),
          organizerPaymentsProvider(
            _who,
          ).overrideWithValue((provider: 'Example Pay', connection: payments)),
          hostMessagingSetupProvider('org-1').overrideWithValue(whatsapp),
          organizerWebAddressStandingProvider(
            'org-1',
          ).overrideWithBuild((ref, notifier) => address.requireValue),
          hostAttentionProjectionProvider('org-1').overrideWithValue(
            AsyncData(
              HostAttentionProjection(
                organizerId: 'org-1',
                policyVersion: hostAttentionPolicyVersion,
                items: server,
                coverage: hostAttentionCatalogCoverage,
                evaluatedAt: todayNow,
                sourceCoverage: HostAttentionSourceCoverage.complete,
              ),
            ),
          ),
          hostTodaySetupProvider(_who).overrideWithValue(setup),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            todos = watchHostTodos(
              ref.watch,
              _who,
              now: todayNow,
              locale: 'en',
            );
            return const SizedBox();
          },
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.pumpWidget(const SizedBox());
    await pumpFeatureUiFor(tester, const Duration(minutes: 3));
    return todos;
  }
}

List<HostAttentionKind> _kinds(Iterable<HostAttentionItem> items) => [
  for (final item in items) item.kind,
];

void main() {
  setUpAll(initializeDateFormatting);
  final l10n = lookupAppLocalizations(const Locale('en'));
  String line(HostTodos todos, HostAttentionKind kind) => HostAttentionCopy.of(
    todos.items.singleWhere((item) => item.kind == kind),
    l10n,
  ).body;

  testWidgets('everything there is to do is one list, each under the level '
      'its kind has', (tester) async {
    final reads = _Reads()
      ..refunds = (() async => [
        _refund(120000, days: 4),
        _refund(4999, currency: 'USD'),
      ])
      ..bills = [
        organizerBill(id: 'nov', dueAt: DateTime(2026, 12, 15)),
        organizerBill(
          id: 'sep',
          month: DateTime(2026, 9),
          dueAt: DateTime(2026, 10, 15),
        ),
        organizerBill(
          id: 'aug',
          month: DateTime(2026, 8),
          dueAt: DateTime(2026, 9, 15),
          status: HostOrganizerBillStatus.paid,
        ),
      ]
      ..approvals = [_approval, _approval]
      ..payments = OrganizerConnection.broken
      ..whatsapp = AsyncData(_whatsapp())
      ..address = AsyncData(_address(WebAddressStatus.waiting))
      ..setup = [
        HostAttentionItem.onPhone(
          HostAttentionKind.organizerPage,
          sourceId: 'org-1',
          dueAt: todayNow,
        ),
      ];
    final todos = await reads.todos(tester);
    expect(todos.checking, isFalse);
    expect(_kinds(todos.of(HostAttentionLevel.needsYou)), [
      HostAttentionKind.refundByHand,
      HostAttentionKind.billPayment,
      HostAttentionKind.agentApproval,
      HostAttentionKind.paymentConnectionBroken,
    ]);
    expect(_kinds(todos.of(HostAttentionLevel.pickUp)), [
      HostAttentionKind.whatsappConnectionUnfinished,
      HostAttentionKind.webAddressUnfinished,
    ]);
    expect(_kinds(todos.of(HostAttentionLevel.whenYouHaveTime)), [
      HostAttentionKind.organizerPage,
    ]);

    expect(
      line(todos, HostAttentionKind.refundByHand),
      r'₹1,200 + $49.99 to send back · the first waiting 4 days',
    );
    // The unpaid bill due first, and never an amount.
    expect(
      line(todos, HostAttentionKind.billPayment),
      'September bill, due Oct 15',
    );
    expect(
      line(todos, HostAttentionKind.agentApproval),
      'Update to 38 guests of Harbor Night Run, and 1 more',
    );

    // Each marks the page it lives on; optional work marks none.
    HostAttentionKind? on(HostAttentionDestinationRoute route) =>
        todos.on(route)?.kind;
    expect(
      on(HostAttentionDestinationRoute.hostOrganizerPayments),
      HostAttentionKind.paymentConnectionBroken,
    );
    expect(
      on(HostAttentionDestinationRoute.hostOrganizerBill),
      HostAttentionKind.billPayment,
    );
    expect(on(HostAttentionDestinationRoute.hostOrganizerPage), isNull);
    expect(todos.has(HostAttentionKind.organizerPage), isTrue);
  });

  testWidgets('a paid event that needs the account takes the place of the '
      'phone’s own entry', (tester) async {
    final needed = HostAttentionItem.onPhone(
      HostAttentionKind.payoutSetup,
      sourceId: 'org-1',
      dueAt: todayNow,
      context: const HostAttentionContext(
        eventName: 'Harbor Quiz Night',
        count: 1,
      ),
    );
    final reads = _Reads()
      ..payments = OrganizerConnection.unfinished
      ..server = [needed];
    final todos = await reads.todos(tester);
    expect(todos.items, [needed]);
    expect(
      line(todos, HostAttentionKind.payoutSetup),
      'Guests can’t pay for Harbor Quiz Night until you finish',
    );

    reads.server = const [];
    expect(_kinds((await reads.todos(tester)).items), [
      HostAttentionKind.paymentConnectionUnfinished,
    ]);
  });

  testWidgets('what Meta or we are still checking is nobody’s to do', (
    tester,
  ) async {
    final reads = _Reads()
      ..address = AsyncData(_address(WebAddressStatus.settingUp));
    for (final setup in [
      _whatsapp(test: 'pending'),
      _whatsapp(approved: false),
    ]) {
      reads.whatsapp = AsyncData(setup);
      expect((await reads.todos(tester)).items, isEmpty);
    }
  });

  testWidgets('a host is asked only for what they can do', (tester) async {
    final reads = _Reads()
      ..member = const OrganizerMember(
        isOwner: false,
        can: OrganizerPermission.eventsPick,
        ownerName: 'Meher',
      )
      ..refunds = (() async => [_refund(120000)])
      ..bills = [organizerBill()]
      ..payments = OrganizerConnection.broken
      ..whatsapp = AsyncData(_whatsapp())
      ..address = AsyncData(_address(WebAddressStatus.stopped));
    expect(_kinds((await reads.todos(tester)).items), [
      HostAttentionKind.whatsappConnectionUnfinished,
    ]);

    reads.member = const OrganizerMember(
      isOwner: false,
      can: {OrganizerPermission.door},
      ownerName: 'Meher',
    );
    expect((await reads.todos(tester)).items, isEmpty);
  });

  testWidgets('an unread list is no all-clear, and a failed read leaves the '
      'rest standing', (tester) async {
    final reads = _Reads()..whatsapp = const AsyncLoading();
    expect((await reads.todos(tester)).checking, isTrue);

    reads
      ..whatsapp = AsyncError(StateError('offline'), StackTrace.empty)
      ..refunds = (() async => throw StateError('offline'))
      ..approvals = [_approval];
    final todos = await reads.todos(tester);
    expect(todos.checking, isFalse);
    expect(_kinds(todos.items), [HostAttentionKind.agentApproval]);
  });

  for (final fails in [false, true]) {
    testWidgets('Today asks the server once while it stays open'
        '${fails ? ', also when that fails' : ''}', (tester) async {
      final agents = _Agents(fails: fails);
      final refunds = _Refunds(
        () async => fails ? throw StateError('offline') : [_refund(120000)],
      );
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          hostOperableOrganizersProvider(
            'host-1',
          ).overrideWithValue(AsyncData([_organizer])),
          hostOrganizerSelectionProvider(
            'host-1',
          ).overrideWithBuild((ref, notifier) => null),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          hostTodayControllerProvider.overrideWith(
            (ref, request) =>
                const HostTodayState(status: HostTodayStatus.empty),
          ),
          agentConnectionsRepositoryProvider.overrideWithValue(agents),
          organizerRefundsRepositoryProvider.overrideWithValue(refunds),
        ],
      );
      addTearDown(container.dispose);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HostTodayScreen(now: todayNow),
          ),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
      }

      expect(agents.reads, 1);
      expect(refunds.reads, 1);
      expect(find.text('Make 1 refund'), fails ? findsNothing : findsOneWidget);
      expect(
        find.text(_approval.headline),
        fails ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await pumpFeatureUiFor(tester, const Duration(minutes: 3));
    });
  }
}

class _Agents extends Fake implements AgentConnectionsRepository {
  _Agents({required this.fails});

  final bool fails;
  int reads = 0;

  @override
  Future<List<AgentApproval>> approvals() async {
    reads++;
    if (fails) throw StateError('offline');
    return [_approval];
  }
}

class _Refunds extends Fake implements OrganizerRefundsRepository {
  _Refunds(this._answer);

  final Future<List<OrganizerRefund>> Function() _answer;
  int reads = 0;

  @override
  Future<List<OrganizerRefund>> list({required String organizerId}) {
    reads++;
    return _answer();
  }
}
