import 'package:catch_host_app/organizer/organizer_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/today/host_todos.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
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
}) => OrganizerState(
  organizer: lanternLane(),
  isOwner: can == null,
  can: can ?? OrganizerPermission.everything,
  ownerName: 'Meher',
  pageLive: pageStep == null,
  hasLink: true,
  pageStep: pageStep,
  pageStarted: pageStarted,
  numbers: numbers,
  stats: numbers == OrganizerNumbers.ready ? _stats : const [],
  payments: payments,
  paymentsProvider: 'Razorpay',
  memberCount: 12,
  planCount: 2,
  whatsapp: whatsapp,
  agentCount: 2,
  accountName: 'Meher',
);

HostAttentionItem _todo(
  HostAttentionKind kind, {
  HostAttentionUrgency urgency = HostAttentionUrgency.immediate,
  HostAttentionContext context = const HostAttentionContext(),
}) => HostAttentionItem.onPhone(
  kind,
  sourceId: 'lantern-lane',
  dueAt: DateTime(2026, 11, 15),
  urgency: urgency,
  context: context,
);

final _pageTodo = _todo(HostAttentionKind.organizerPage);

Finder _row(String id) => find.byKey(ValueKey('organizer-row-$id'));

Future<List<OrganizerAction>> _pump(
  WidgetTester tester,
  OrganizerState state, {
  List<HostAttentionItem> todos = const [],
}) async {
  final actions = <OrganizerAction>[];
  await pumpOrganizerBody(
    tester,
    OrganizerBody(
      state: state,
      todos: HostTodos(items: todos),
      onAction: actions.add,
    ),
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
    final actions = await _pump(tester, _state());

    expect(find.text('312'), findsOneWidget);
    expect(find.text('Up 18%'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Last 30 days'), lessThan(top('Your page')));
    expect(top('Your page'), lessThan(top('Money')));
    expect(top('Money'), lessThan(top('Team and tools')));
    expect(top('Team and tools'), lessThan(top('You')));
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
    expect(find.textContaining('Ask Meher'), findsOneWidget);
    expect(find.text('Last 30 days'), findsNothing);
    expect(_row('settings'), findsOneWidget);
  });

  testWidgets('a page guests can’t see says what comes next and opens its '
      'history', (tester) async {
    final actions = await _pump(
      tester,
      _state(pageStep: OrganizerPageStep.pictures),
      todos: [_pageTodo],
    );
    expect(find.text('Your page is almost ready'), findsOneWidget);
    await tester.tap(find.text('Finish page'));
    await tester.tap(find.byKey(const ValueKey('organizer-journey')));
    expect(actions, [OrganizerAction.editPage, OrganizerAction.journey]);

    await _pump(
      tester,
      _state(pageStep: OrganizerPageStep.words, pageStarted: false),
      todos: [_pageTodo],
    );
    expect(find.text('Set up page'), findsOneWidget);

    // Hidden on Today, or the owner's to do: nothing is asked here either.
    await _pump(tester, _state(pageStep: OrganizerPageStep.show));
    expect(find.text('Your page is almost ready'), findsNothing);
  });

  testWidgets('numbers load, fail with a retry, and wait for a first event', (
    tester,
  ) async {
    await _pump(tester, _state(numbers: OrganizerNumbers.loading));
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('312'), findsNothing);

    var actions = await _pump(tester, _state(numbers: OrganizerNumbers.failed));
    await tester.tap(find.text('Try again'));
    expect(actions, [OrganizerAction.retryNumbers]);

    actions = await _pump(tester, _state(numbers: OrganizerNumbers.none));
    await tester.tap(find.text('Create an event'));
    expect(actions, [OrganizerAction.createEvent]);
  });

  testWidgets('a row says what there is to do on its page, as Today does', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(
        payments: OrganizerConnection.broken,
        whatsapp: OrganizerConnection.unfinished,
      ),
      todos: [
        _todo(
          HostAttentionKind.paymentConnectionBroken,
          context: const HostAttentionContext(provider: 'Razorpay'),
        ),
        _todo(HostAttentionKind.whatsappConnectionUnfinished),
        _todo(
          HostAttentionKind.refundByHand,
          context: const HostAttentionContext(
            subjectLabel: '₹1,800',
            count: 2,
            days: 4,
          ),
        ),
        _todo(
          HostAttentionKind.billPayment,
          context: const HostAttentionContext(subjectLabel: 'October'),
        ),
        _todo(
          HostAttentionKind.agentApproval,
          context: const HostAttentionContext(
            subjectLabel: 'Update to 38 guests of Harbor Night Run',
            count: 1,
          ),
        ),
      ],
    );
    for (final (id, note, badge) in const [
      ('payments', 'Razorpay needs you to sign in again', 'Fix'),
      ('sales', '₹1,800 to send back · the first waiting 4 days', 'To do'),
      // App Store guideline 3.1.3(f): what the organizer owes stays off the
      // app.
      ('bill', 'October bill, due 15 Nov', 'Overdue'),
      ('whatsapp', 'Messages don’t come from your number yet', 'To do'),
      ('agents', 'Update to 38 guests of Harbor Night Run', 'To do'),
    ]) {
      for (final text in [note, badge]) {
        expect(
          find.descendant(of: _row(id), matching: find.text(text)),
          findsOneWidget,
          reason: '$id: $text',
        );
      }
    }

    // A bill that isn't late yet is only to do.
    await _pump(
      tester,
      _state(),
      todos: [
        _todo(
          HostAttentionKind.billPayment,
          urgency: HostAttentionUrgency.soon,
          context: const HostAttentionContext(subjectLabel: 'October'),
        ),
      ],
    );
    expect(find.text('To do'), findsOneWidget);
    expect(find.text('Overdue'), findsNothing);
  });

  testWidgets('something others are checking says it is waiting', (
    tester,
  ) async {
    await _pump(tester, _state(whatsapp: OrganizerConnection.waiting));
    expect(find.text('Nothing for you to do yet'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.text('To do'), findsNothing);
  });

  test('the page address drops its scheme and trailing slash', () {
    expect(
      organizerPageLink(Uri.parse('${Brand.webOrigin}/lanternlane/')),
      '${Brand.webDomain}/lanternlane',
    );
  });
}
