import 'package:catch_host_app/organizer/organizer_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

const _stats = [
  OrganizerStat(
    kind: OrganizerStatKind.bookings,
    value: 312,
    previousValue: 264,
  ),
  OrganizerStat(
    kind: OrganizerStatKind.ticketSales,
    value: 14800000,
    previousValue: 13300000,
    currencyCode: 'INR',
  ),
  OrganizerStat(kind: OrganizerStatKind.pageVisits, value: 940),
  OrganizerStat(kind: OrganizerStatKind.followers, value: 1284),
];

OrganizerState _state({
  Set<OrganizerPermission>? can,
  OrganizerPageStep? pageStep,
  bool pageStarted = true,
  OrganizerNumbers numbers = OrganizerNumbers.ready,
  OrganizerConnection? payments = OrganizerConnection.ready,
  OrganizerConnection? whatsapp = OrganizerConnection.ready,
  int refundsToMake = 0,
  HostOrganizerBill? bill,
  DateTime? now,
  bool accessPending = false,
  bool accessFailed = false,
  bool refundsUnread = false,
}) => OrganizerState(
  organizer: lanternLane(),
  isOwner: can == null,
  can: can ?? OrganizerPermission.everything,
  ownerName: 'Meher',
  accessPending: accessPending,
  accessFailed: accessFailed,
  refundsUnread: refundsUnread,
  pageLive: pageStep == null,
  hasLink: true,
  pageStep: pageStep,
  pageStarted: pageStarted,
  numbers: numbers,
  stats: numbers == OrganizerNumbers.ready ? _stats : const [],
  payments: payments,
  paymentsProvider: 'Razorpay',
  refundsToMake: refundsToMake,
  memberCount: 12,
  planCount: 2,
  bill: bill,
  now: now ?? organizerNow,
  whatsapp: whatsapp,
  agentCount: 2,
  accountName: 'Meher',
);

Finder _row(String id) => find.byKey(ValueKey('organizer-row-$id'));

Future<List<OrganizerAction>> _pump(
  WidgetTester tester,
  OrganizerState state,
) async {
  final actions = <OrganizerAction>[];
  await pumpOrganizerBody(
    tester,
    OrganizerBody(state: state, onAction: actions.add),
  );
  return actions;
}

const _rows = {
  'notes': OrganizerAction.pageNotes,
  'payments': OrganizerAction.payments,
  'sales': OrganizerAction.sales,
  'memberships': OrganizerAction.memberships,
  'bill': OrganizerAction.bill,
  'team': OrganizerAction.team,
  'whatsapp': OrganizerAction.whatsapp,
  'agents': OrganizerAction.agents,
  'settings': OrganizerAction.settings,
  'help': OrganizerAction.help,
};

void main() {
  testWidgets('the owner sees thirty days, money, the team and tools, then '
      'their own rows', (tester) async {
    final actions = await _pump(tester, _state(bill: organizerBill()));

    expect(find.text('312'), findsOneWidget);
    expect(find.text('Up 18%'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Last 30 days'), lessThan(top('Your page')));
    expect(top('Your page'), lessThan(top('Money')));
    expect(top('Money'), lessThan(top('Team and tools')));
    expect(top('Team and tools'), lessThan(top('You')));
    // App Store guideline 3.1.3(f): what the organizer owes stays off the app.
    expect(find.text('October bill, due Nov 15'), findsOneWidget);
    expect(find.textContaining('7,400'), findsNothing);
    // Nothing about running events or messaging guests lives here.
    for (final moved in ['Event defaults', 'Live event guide', 'Audience']) {
      expect(find.text(moved), findsNothing);
    }

    await tester.tap(find.byKey(const ValueKey('organizer-stat-bookings')));
    for (final id in _rows.keys) {
      await tester.ensureVisible(_row(id));
      await tester.tap(_row(id));
    }
    expect(actions, [OrganizerAction.insights, ..._rows.values]);
  });

  testWidgets('a host sees only the rows they can use', (tester) async {
    await _pump(tester, _state(can: OrganizerPermission.eventsPick));
    for (final id in ['payments', 'sales', 'memberships', 'bill']) {
      expect(_row(id), findsNothing, reason: id);
    }
    expect(find.text('Money'), findsNothing);
    for (final id in ['notes', 'team', 'whatsapp', 'settings', 'help']) {
      expect(_row(id), findsOneWidget, reason: id);
    }

    await _pump(tester, _state(can: const {OrganizerPermission.sales}));
    expect(_row('sales'), findsOneWidget);
    expect(_row('notes'), findsNothing);
    expect(_row('payments'), findsNothing);
    expect(_row('whatsapp'), findsNothing);
  });

  testWidgets('a host with nothing on reads who to ask', (tester) async {
    await _pump(
      tester,
      _state(can: const {}, numbers: OrganizerNumbers.hidden),
    );
    expect(find.byKey(const ValueKey('organizer-nothing-on')), findsOneWidget);
    expect(find.text('Meher can choose what you see here.'), findsOneWidget);
    expect(find.text('Last 30 days'), findsNothing);
    for (final id in ['team', 'settings', 'help']) {
      expect(_row(id), findsOneWidget, reason: id);
    }
  });

  testWidgets('access that is read, or that failed, is not nothing', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(
        can: const {},
        numbers: OrganizerNumbers.hidden,
        accessPending: true,
      ),
    );
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.byKey(const ValueKey('organizer-nothing-on')), findsNothing);

    final actions = await _pump(
      tester,
      _state(
        can: const {},
        numbers: OrganizerNumbers.hidden,
        accessFailed: true,
      ),
    );
    expect(find.text('We couldn’t load your access'), findsOneWidget);
    expect(find.byKey(const ValueKey('organizer-nothing-on')), findsNothing);
    expect(_row('settings'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(actions, [OrganizerAction.retryAccess]);
  });

  testWidgets('refunds that cannot be read are said on the Sales row', (
    tester,
  ) async {
    await _pump(tester, _state(refundsUnread: true));
    expect(
      find.descendant(
        of: _row('sales'),
        matching: find.text('We couldn’t load refunds to make'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a page guests can’t see says what comes next and opens its '
      'history', (tester) async {
    final actions = await _pump(
      tester,
      _state(pageStep: OrganizerPageStep.pictures),
    );
    expect(find.text('Your page is almost ready'), findsOneWidget);
    await tester.tap(find.text('Finish page'));
    await tester.tap(find.byKey(const ValueKey('organizer-journey')));
    expect(actions, [OrganizerAction.editPage, OrganizerAction.journey]);

    await _pump(
      tester,
      _state(pageStep: OrganizerPageStep.words, pageStarted: false),
    );
    expect(find.text('Set up page'), findsOneWidget);

    // A host can finish the page, but only the owner turns it on.
    await _pump(
      tester,
      _state(
        can: OrganizerPermission.eventsPick,
        pageStep: OrganizerPageStep.show,
      ),
    );
    expect(find.textContaining('Only Meher can turn it on'), findsOneWidget);
    expect(find.text('Finish page'), findsNothing);
  });

  testWidgets('numbers load, fail with a retry, and wait for a first event', (
    tester,
  ) async {
    await _pump(tester, _state(numbers: OrganizerNumbers.loading));
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('312'), findsNothing);

    final actions = await _pump(
      tester,
      _state(numbers: OrganizerNumbers.failed),
    );
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('We couldn’t load your numbers'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(actions, [OrganizerAction.retryNumbers]);

    await _pump(tester, _state(numbers: OrganizerNumbers.none));
    expect(
      find.text('Bookings, sales and visits show here once you have an event'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('rows say what needs doing', (tester) async {
    await _pump(
      tester,
      _state(
        payments: OrganizerConnection.broken,
        whatsapp: OrganizerConnection.unfinished,
        refundsToMake: 2,
        bill: organizerBill(),
        now: DateTime(2026, 11, 20),
      ),
    );
    expect(find.text('Razorpay needs you to sign in again'), findsOneWidget);
    expect(find.text('Fix'), findsOneWidget);
    expect(find.text('2 refunds to make'), findsOneWidget);
    expect(find.text('Finish setting up your number'), findsOneWidget);
    expect(find.text('To do'), findsNWidgets(2));
    expect(find.text('Overdue'), findsOneWidget);
  });

  test('the page address drops its scheme and trailing slash', () {
    expect(
      organizerPageLink(Uri.parse('${Brand.webOrigin}/lanternlane/')),
      '${Brand.webDomain}/lanternlane',
    );
  });
}
