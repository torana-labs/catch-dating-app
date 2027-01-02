import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/today/host_today_body.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_host_app/today/host_todos.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_applications_row.dart';
import 'package:catch_insights/parts/host_attention_row.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/programs/staff_invite_fixtures.dart';

final _tonight = todayEvent('tonight', start: DateTime(2026, 10, 27, 19, 30));
final _run = todayEvent(
  'run',
  name: 'Salt Air Social Run',
  start: DateTime(2026, 11, 1, 6, 30),
  booked: 32,
  capacity: 40,
);
final _supper = todayEvent(
  'supper',
  name: 'Long Table Supper',
  start: DateTime(2026, 10, 29, 20),
  booked: 14,
  capacity: 14,
);

/// Something to do that isn't about one event, as the phone makes it.
HostAttentionItem _todo(
  HostAttentionKind kind, {
  HostAttentionUrgency urgency = HostAttentionUrgency.immediate,
  bool blocking = false,
  HostAttentionContext context = const HostAttentionContext(),
}) => HostAttentionItem.onPhone(
  kind,
  sourceId: 'org-1',
  dueAt: todayNow,
  urgency: urgency,
  blocking: blocking,
  context: context,
);

HostTodayState _content({
  bool live = false,
  HostTodayNeedsYou? needsYou,
  bool statsPending = false,
}) => HostTodayState(
  status: HostTodayStatus.content,
  tonight: HostTodayTonight(event: _tonight, isLive: live, newFaces: 9),
  needsYou:
      needsYou ??
      HostTodayNeedsYou(
        items: [
          todayAttention('join', dueAt: DateTime(2026, 10, 27, 18)),
          todayAttention(
            'waitlist',
            kind: HostAttentionKind.eventWaitlistReview,
            urgency: HostAttentionUrgency.soon,
            dueAt: DateTime(2026, 10, 27, 18, 30),
          ),
        ],
        dueBeforeDoors: 2,
      ),
  thisWeek: [_supper, _run],
  lastThirtyDays: const [
    HostTodayStat(
      kind: HostTodayStatKind.bookings,
      value: 312,
      previousValue: 264,
    ),
    HostTodayStat(
      kind: HostTodayStatKind.ticketSales,
      value: 14800000,
      previousValue: 13300000,
      currencyCode: 'INR',
    ),
  ],
  statsPending: statsPending,
);

class _Calls {
  final joined = <ProgramStaffInvite>[];
  final events = <Event>[];
  final attention = <HostAttentionItem>[];
  final requests = <HostTodayRequestFocus>[];
  final actions = <HostTodayAction>[];
  int applications = 0;
  int viewEvents = 0;
  int insights = 0;
  int retries = 0;
}

Future<_Calls> _pump(
  WidgetTester tester,
  HostTodayState state, {
  Size size = const Size(390, 1800),
  List<ProgramStaffInvite> invites = const [],
  List<HostTodayUnfinished> unfinished = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: CatchScreen(
          body: HostTodayBody(
            state: state,
            now: todayNow,
            onOpenEvent: calls.events.add,
            onOpenAttention: calls.attention.add,
            onOpenRequests: calls.requests.add,
            onOpenApplications: () => calls.applications++,
            onAction: calls.actions.add,
            onViewEvents: () => calls.viewEvents++,
            onOpenInsights: () => calls.insights++,
            onRetry: () => calls.retries++,
            invites: invites,
            onJoinInvite: calls.joined.add,
            unfinished: unfinished,
            onOpenUnfinished: (_) {},
            onHideSetup: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return calls;
}

void main() {
  for (final size in const [Size(390, 1800), Size(1280, 1400)]) {
    testWidgets('unfinished work follows Needs you, and waits while an '
        'event is live, ${size.width} wide', (tester) async {
      final unfinished = [
        HostTodayPhoneDraft(
          draft: EventDraft(
            id: 'draft-1',
            organizerId: 'org-1',
            savedAt: todayNow,
            name: 'Rooftop Supper',
          ),
          left: 4,
          total: 6,
        ),
      ];
      final title = find.text('Pick up where you left off');
      HostTodayState day({required bool live}) =>
          _content(live: live).withTodos(
            HostTodos(
              items: [
                _todo(HostAttentionKind.whatsappConnectionUnfinished),
                _todo(HostAttentionKind.dressRehearsal),
              ],
            ),
          );
      final calls = await _pump(
        tester,
        day(live: false),
        size: size,
        unfinished: unfinished,
      );
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Needs you'), lessThan(tester.getTopLeft(title).dy));
      expect(tester.getTopLeft(title).dy, lessThan(top('When you have time')));
      // A connection has no day, so it comes after the drafts.
      expect(
        top('Rooftop Supper'),
        lessThan(top('Finish setting up WhatsApp')),
      );
      await tester.tap(find.text('Finish setting up WhatsApp'));
      await tester.tap(find.text('Start a practice run'));
      expect(calls.attention.map((item) => item.kind), [
        HostAttentionKind.whatsappConnectionUnfinished,
        HostAttentionKind.dressRehearsal,
      ]);
      await _pump(tester, day(live: true), size: size, unfinished: unfinished);
      expect(title, findsNothing);
      expect(find.text('When you have time'), findsNothing);
    });
  }

  for (final size in const [Size(390, 1800), Size(1280, 1400)]) {
    testWidgets('a staff invite sits above Needs you, ${size.width} wide', (
      tester,
    ) async {
      final invite = staffInvite();
      final calls = await _pump(
        tester,
        const HostTodayState(status: HostTodayStatus.empty),
        size: size,
        invites: [invite],
      );
      final title = find.text(invite.programTitle!);
      expect(
        tester.getTopLeft(title).dy,
        lessThan(tester.getTopLeft(find.text('Needs you')).dy),
      );
      await tester.tap(find.text('Join'));
      expect(calls.joined, [invite]);
    });
  }

  testWidgets('several applications are one row that opens the list, and one '
      'alone stays its own', (tester) async {
    HostTodayState waiting(int count) => HostTodayState(
      status: HostTodayStatus.empty,
      needsYou: HostTodayNeedsYou(
        items: [
          for (var index = 0; index < count; index++)
            todayAttention(
              'application-$index',
              kind: HostAttentionKind.applicationReview,
              dueAt: DateTime(2026, 10, 27, 18),
            ),
        ],
      ),
    );
    final calls = await _pump(tester, waiting(3));
    await tester.tap(find.byType(HostApplicationsRow));
    expect(calls.applications, 1);
    expect(calls.attention, isEmpty);

    await _pump(tester, waiting(1));
    expect(find.byType(HostApplicationsRow), findsNothing);
    expect(find.byType(HostAttentionRow), findsOneWidget);
  });

  testWidgets('what isn’t about an event is sorted in among the work', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _content().withTodos(
        HostTodos(
          items: [
            _todo(
              HostAttentionKind.agentApproval,
              context: const HostAttentionContext(
                subjectLabel: 'Update to 38 guests of Harbor Night Run',
                count: 3,
              ),
            ),
            _todo(
              HostAttentionKind.refundByHand,
              blocking: true,
              context: const HostAttentionContext(
                subjectLabel: '₹1,800',
                count: 2,
                days: 4,
              ),
            ),
            _todo(
              HostAttentionKind.billPayment,
              urgency: HostAttentionUrgency.upcoming,
              context: const HostAttentionContext(subjectLabel: 'September'),
            ),
          ],
        ),
      ),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    // A guest waiting for their money comes before everything else due now.
    expect(
      top('Make 2 refunds'),
      lessThan(top('Your agent needs your approval')),
    );
    expect(
      top('Your agent needs your approval'),
      lessThan(top('2 people asked to join')),
    );
    expect(
      top('2 people are waiting for a place'),
      lessThan(top('Your ${Brand.name} bill is due')),
    );
    expect(find.text('Still checking'), findsNothing);
    // App Store guideline 3.1.3(f): what the organizer owes stays off the app.
    expect(find.text('September bill, due 27 Oct'), findsOneWidget);

    await tester.tap(
      find.text('₹1,800 to send back · the first waiting 4 days'),
    );
    await tester.tap(
      find.text('Update to 38 guests of Harbor Night Run, and 2 more'),
    );
    expect(calls.attention.map((item) => item.destination.route), [
      HostAttentionDestinationRoute.hostOrganizerSales,
      HostAttentionDestinationRoute.hostOrganizerAgents,
    ]);
  });

  testWidgets('content shows tonight, its actions, the work, the week and '
      'the stats in board order', (tester) async {
    final calls = await _pump(tester, _content());

    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    expect(find.text('Tonight · doors at 7:30 PM'), findsOneWidget);
    expect(find.text('Booked'), findsWidgets);
    expect(find.text('Waitlist'), findsOneWidget);
    expect(find.text('New faces'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('Live console'), findsNothing);
    expect(find.text('2 before doors'), findsOneWidget);
    expect(find.text('Long Table Supper'), findsOneWidget);
    expect(find.text('Full'), findsOneWidget);
    expect(find.text('8 left'), findsOneWidget);
    expect(find.text('312'), findsOneWidget);
    expect(find.text('Up 18%'), findsOneWidget);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Tuesday Trivia Night'), lessThan(top('Open the door')));
    expect(top('Open the door'), lessThan(top('Needs you')));
    expect(top('Needs you'), lessThan(top('This week')));
    expect(top('This week'), lessThan(top('Last 30 days')));

    await tester.tap(find.text('Open the door'));
    await tester.tap(find.text('Message guests'));
    expect(calls.actions, [
      HostTodayAction.openDoor,
      HostTodayAction.messageGuests,
    ]);

    await tester.tap(find.text('Tuesday Trivia Night'));
    await tester.tap(find.text('Salt Air Social Run'));
    expect(calls.events.map((event) => event.id), ['tonight', 'run']);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('host-today-attention-join')),
        matching: find.byIcon(CatchIcons.disclosure),
      ),
    );
    expect(calls.attention.single.id, 'join');

    await tester.tap(find.text('All events'));
    await tester.tap(find.text('Insights'));
    expect(calls.viewEvents, 1);
    expect(calls.insights, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a join request item with people waiting opens the requests '
      'queue there; one with nobody in the read keeps its destination', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _content(
        needsYou: HostTodayNeedsYou(
          items: [
            todayAttention('join', dueAt: DateTime(2026, 10, 27, 18)),
            todayAttention(
              'waitlist',
              kind: HostAttentionKind.eventWaitlistReview,
              dueAt: DateTime(2026, 10, 27, 18, 30),
            ),
          ],
          requests: [todayRequest('zoya', HostRequestKind.request)],
        ),
      ),
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('host-today-attention-join')),
        matching: find.byIcon(CatchIcons.disclosure),
      ),
    );
    expect(calls.requests, const [
      HostTodayRequestFocus(eventId: 'tonight', kind: HostRequestKind.request),
    ]);
    expect(calls.attention, isEmpty);

    await tester.tap(
      find.byKey(const ValueKey<String>('host-today-attention-waitlist')),
    );
    expect(calls.attention.single.id, 'waitlist');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('past the first hundred people the list says so', (tester) async {
    await _pump(
      tester,
      _content(
        needsYou: HostTodayNeedsYou(
          items: [todayAttention('join', dueAt: DateTime(2026, 10, 27, 18))],
          requests: [todayRequest('zoya', HostRequestKind.request)],
          requestsComplete: false,
        ),
      ),
    );
    expect(find.textContaining('Showing the first people'), findsOneWidget);
  });

  testWidgets('a live event adds the live console', (tester) async {
    final calls = await _pump(tester, _content(live: true));

    await tester.tap(find.text('Live console'));
    expect(calls.actions, [HostTodayAction.liveConsole]);
  });

  testWidgets('with nothing to feature there are no buttons and the sections '
      'say they are empty', (tester) async {
    await _pump(tester, const HostTodayState(status: HostTodayStatus.empty));

    expect(find.byType(CatchEventCard), findsNothing);
    expect(find.text('Open the door'), findsNothing);
    expect(find.text('Nothing needs you right now.'), findsOneWidget);
    expect(find.text('Nothing else on this week.'), findsOneWidget);
    expect(find.text('These numbers aren’t ready yet.'), findsOneWidget);
    // New event is the top bar's.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CatchButton &&
            widget.variant == CatchButtonVariant.primary,
      ),
      findsNothing,
    );
    expect(find.text('New event'), findsNothing);
  });

  testWidgets('an attention source still loading is not an all-clear', (
    tester,
  ) async {
    await _pump(
      tester,
      _content(needsYou: const HostTodayNeedsYou(checking: true)),
    );

    expect(find.text('Still checking'), findsOneWidget);
    expect(find.text('Nothing needs you right now.'), findsNothing);
  });

  testWidgets('a failed attention read offers a retry', (tester) async {
    final calls = await _pump(
      tester,
      _content(needsYou: const HostTodayNeedsYou(failed: true)),
    );

    expect(find.text('Nothing needs you right now.'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(calls.retries, 1);
  });

  testWidgets('the report still loading shows the stat shape', (tester) async {
    await _pump(tester, _content(statsPending: true));

    expect(find.byType(CatchSkeleton), findsOneWidget);
    expect(find.text('These numbers aren’t ready yet.'), findsNothing);
  });

  testWidgets('loading draws the board shape from the real components', (
    tester,
  ) async {
    await _pump(tester, const HostTodayState.loading());

    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.byType(CatchEventCard), findsOneWidget);
    expect(find.byType(CatchEventRow), findsNWidgets(2));
    final week = HostTodayState.sample.thisWeek;
    expect({for (final event in week) event.id}, hasLength(week.length));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a desktop lays the work out beside the week', (tester) async {
    await _pump(tester, _content(), size: const Size(1440, 1200));

    final week = tester.getTopLeft(find.text('This week'));
    final needsYou = tester.getTopLeft(find.text('Needs you'));
    expect(needsYou.dx, greaterThan(week.dx));
  });
}
