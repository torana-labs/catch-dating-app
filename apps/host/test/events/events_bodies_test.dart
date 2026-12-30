import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_close_out_body.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/events/event_guests_body.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_plan_body.dart';
import 'package:catch_host_app/events/event_plan_state.dart';
import 'package:catch_host_app/events/event_publish_body.dart';
import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_host_app/events/event_workspace_body.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_host_app/events/events_body.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/rehearsal_body.dart';
import 'package:catch_host_app/events/rehearsal_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/host_events_function_row.dart';
import 'package:catch_programmes/parts/host_events_program_row.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  CatchThemeMode theme = CatchThemeMode.day,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        theme: theme,
        child: CatchScreen(body: body),
      ),
    ),
  );
  await tester.pump();
}

final _failure = StateError('The read was refused');

void main() {
  setUpAll(loadCatchTestFonts);

  group('Events', () {
    Future<List<Object>> pumpEvents(
      WidgetTester tester,
      HostEventsState state, {
      HostEventsView view = HostEventsView.upcoming,
    }) async {
      final calls = <Object>[];
      await _pump(
        tester,
        HostEventsBody(
          state: state,
          now: eventsNow,
          view: view,
          onOpenEvent: calls.add,
          onOpenDraft: calls.add,
          onOpenProgram: calls.add,
          onOpenFunction: calls.add,
          onNewEvent: () => calls.add('new event'),
          onNewProgram: () => calls.add('new programme'),
          onRetry: () => calls.add('retry'),
          onLoadMorePast: () => calls.add('load more'),
        ),
      );
      return calls;
    }

    testWidgets('upcoming shows tonight, the program, this week and later '
        'months with counts', (tester) async {
      final calls = await pumpEvents(tester, eventsReady());
      // The screen header owns the switcher; the body draws one view.
      expect(find.text('Upcoming'), findsNothing);
      // The heading alone says it is tonight.
      expect(find.text('Tonight'), findsOneWidget);
      expect(find.text('Tuesday Trivia Night'), findsOneWidget);
      expect(find.text('7:30 PM · 26 booked · 4 waiting'), findsOneWidget);
      expect(find.text('Programs'), findsOneWidget);
      expect(
        find.widgetWithText(HostEventsProgramRow, "Aditi and Kabir's wedding"),
        findsOneWidget,
      );
      expect(find.textContaining('5 functions'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('8 left'), findsOneWidget);
      expect(find.text('Full'), findsOneWidget);
      expect(find.text('Later in November'), findsOneWidget);

      await tester.tap(find.text('Salt Air Social Run'));
      await tester.tap(find.text('New program'));
      expect(calls.whereType<String>(), contains('new programme'));
      expect(calls.first, comingEvents[1]);
    });

    testWidgets('with no program the section still offers a new one', (
      tester,
    ) async {
      final calls = await pumpEvents(tester, eventsReady(programs: false));
      expect(find.text('No programs yet'), findsOneWidget);
      await tester.tap(find.text('New program'));
      expect(calls, ['new programme']);
    });

    testWidgets('programs that were never read are not called none', (
      tester,
    ) async {
      await pumpEvents(
        tester,
        HostEventsState(status: HostEventsStatus.ready, upcoming: comingEvents),
      );
      expect(find.text('No programs yet'), findsNothing);
      expect(find.text('Programs'), findsOneWidget);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });

    testWidgets('programs that could not be read say so and try again', (
      tester,
    ) async {
      final calls = await pumpEvents(
        tester,
        HostEventsState(
          status: HostEventsStatus.ready,
          upcoming: comingEvents,
          programsFailed: true,
        ),
      );
      expect(find.text('Programs'), findsOneWidget);
      expect(find.text('No programs yet'), findsNothing);
      expect(find.text('We couldn’t load programs'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(calls, ['retry']);
    });

    testWidgets('a host with no events yet is offered the first one', (
      tester,
    ) async {
      final calls = await pumpEvents(
        tester,
        const HostEventsState(status: HostEventsStatus.ready, programs: []),
      );
      expect(find.text('No events yet'), findsOneWidget);
      await tester.tap(find.text('New event'));
      expect(calls, ['new event']);
    });

    testWidgets('nothing so far with a read still out is not no events', (
      tester,
    ) async {
      await pumpEvents(
        tester,
        const HostEventsState(status: HostEventsStatus.ready),
      );
      expect(find.text('No events yet'), findsNothing);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });

    testWidgets('past events: loading, failed and none read differently', (
      tester,
    ) async {
      await pumpEvents(
        tester,
        const HostEventsState(
          status: HostEventsStatus.ready,
          historyLoading: true,
          programs: [],
        ),
        view: HostEventsView.past,
      );
      expect(find.text('No past events yet'), findsNothing);
      expect(find.byType(CatchSkeleton), findsWidgets);

      final calls = await pumpEvents(
        tester,
        const HostEventsState(
          status: HostEventsStatus.ready,
          historyFailed: true,
          programs: [],
        ),
        view: HostEventsView.past,
      );
      expect(find.text('No past events yet'), findsNothing);
      expect(find.text('We couldn’t load past events'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(calls, ['retry']);

      await pumpEvents(
        tester,
        const HostEventsState(status: HostEventsStatus.ready, programs: []),
        view: HostEventsView.past,
      );
      expect(find.text('No past events yet'), findsOneWidget);
    });

    testWidgets('each function is on its own date, names its program and '
        'opens itself; a cancelled one is left out', (tester) async {
      final calls = await pumpEvents(tester, eventsReady());
      expect(find.text('Later in December'), findsOneWidget);
      expect(find.byType(HostEventsFunctionRow), findsNWidgets(3));
      expect(find.text('Brunch'), findsNothing);
      expect(find.text('4:00 PM · Lakeview Haveli'), findsOneWidget);
      await tester.tap(find.text('Sangeet'));
      final entry = calls.single as HostEventsFunctionEntry;
      expect(entry.program.programId, 'wedding');
      expect(entry.function.functionId, 'sangeet');
    });

    testWidgets('programs are rows, each date in its own color', (
      tester,
    ) async {
      await pumpEvents(tester, eventsReady());
      final formats = tester
          .widgetList<CatchIndexRow>(
            find.descendant(
              of: find.byType(HostEventsProgramRow),
              matching: find.byType(CatchIndexRow),
            ),
          )
          .map((row) => row.date?.format)
          .toList();
      expect(formats, [CatchFormat.dinner, CatchFormat.courts]);
    });

    testWidgets('a finished program moves to Past', (tester) async {
      final done = OrganizerProgramListRow(
        programId: 'done',
        title: 'Meera and Rohan’s wedding',
        kind: 'wedding',
        status: 'active',
        timezone: 'Asia/Kolkata',
        revision: 1,
        startsAt: DateTime(2026, 10, 20),
        endsAt: DateTime(2026, 10, 22),
        functions: [weddingFunction('reception', DateTime(2026, 10, 22, 19))],
      );
      final state = HostEventsState(
        status: HostEventsStatus.ready,
        programs: [done],
      );
      await pumpEvents(tester, state);
      expect(find.text(done.title), findsNothing);
      await pumpEvents(tester, state, view: HostEventsView.past);
      expect(find.text(done.title), findsOneWidget);
      expect(state.countFor(HostEventsView.past, eventsNow), 1);
      expect(state.countFor(HostEventsView.upcoming, eventsNow), 0);
    });

    test('past events nobody has read are not counted as none', () {
      int? past({bool loading = false, bool failed = false}) => HostEventsState(
        status: HostEventsStatus.ready,
        historyLoading: loading,
        historyFailed: failed,
      ).countFor(HostEventsView.past, eventsNow);
      expect(past(loading: true), isNull);
      expect(past(failed: true), isNull);
      expect(past(), 0);
    });

    test('everything today shows, and functions count as coming', () {
      final state = HostEventsState(
        status: HostEventsStatus.ready,
        upcoming: comingEvents,
        programs: [
          OrganizerProgramListRow(
            programId: 'wedding',
            title: 'Wedding',
            kind: 'wedding',
            status: 'active',
            timezone: 'Asia/Kolkata',
            revision: 1,
            functions: [
              weddingFunction('haldi', DateTime(2026, 10, 27, 17)),
              weddingFunction('sangeet', DateTime(2026, 10, 27, 21)),
              // Over by now.
              weddingFunction('pooja', DateTime(2026, 10, 27, 8)),
            ],
          ),
        ],
      );
      expect(state.tonight(eventsNow), hasLength(3));
      expect(
        state.countFor(HostEventsView.upcoming, eventsNow),
        comingEvents.length + 2,
      );
    });

    testWidgets('drafts sit under tonight, and leave with the last one', (
      tester,
    ) async {
      final calls = await pumpEvents(tester, eventsReady());
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Tonight'), lessThan(top('Drafts')));
      expect(top('Drafts'), lessThan(top('Programs')));
      await tester.tap(find.text('Diwali Quiz'));
      expect(calls, hasLength(1));

      await pumpEvents(
        tester,
        const HostEventsState(status: HostEventsStatus.ready),
      );
      expect(find.text('Drafts'), findsNothing);
    });

    testWidgets('drafts that could not be read say so and try again', (
      tester,
    ) async {
      final calls = await pumpEvents(
        tester,
        const HostEventsState(
          status: HostEventsStatus.ready,
          draftsFailed: true,
          programs: [],
        ),
      );
      expect(find.text('We couldn’t load drafts'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(calls, ['retry']);
    });

    testWidgets('past events say who came on their own line', (tester) async {
      await pumpEvents(tester, eventsReady(), view: HostEventsView.past);
      expect(find.text('Sunday Social Run'), findsOneWidget);
      expect(find.textContaining(' came'), findsWidgets);
    });

    testWidgets('loading and error', (tester) async {
      await pumpEvents(tester, const HostEventsState.loading());
      expect(find.byType(CatchSkeleton), findsWidgets);
      final calls = await pumpEvents(
        tester,
        HostEventsState(status: HostEventsStatus.error, error: _failure),
      );
      expect(find.text('We couldn’t load your events'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(calls, ['retry']);
    });
  });

  group('Workspace', () {
    Future<List<Object>> pumpWorkspace(
      WidgetTester tester,
      HostEventWorkspaceState state,
    ) async {
      final calls = <Object>[];
      await _pump(
        tester,
        HostEventWorkspaceBody(
          state: state,
          now: eventsNow,
          onAction: calls.add,
          onRetry: () => calls.add('retry'),
          onBack: () => calls.add('back'),
        ),
      );
      return calls;
    }

    testWidgets('the setup view facts add the arrival message and sales', (
      tester,
    ) async {
      final ready = workspaceReady();
      await pumpWorkspace(
        tester,
        HostEventWorkspaceState(
          status: ready.status,
          event: ready.event,
          plan: ready.plan,
          door: ready.door,
          ticketSalesMinor: 49900,
          ticketsSold: 1,
          arrivalReady: true,
        ),
      );
      expect(find.text('3 of 4 done'), findsOneWidget);
      expect(find.text('Arrival message is ready'), findsOneWidget);
      expect(find.text('1 ticket sold'), findsOneWidget);
    });

    testWidgets('ready shows the poster, the checklist, the links, '
        'the stats and cancel', (tester) async {
      final calls = await pumpWorkspace(tester, workspaceReady());
      expect(find.text('Ready for tonight'), findsOneWidget);
      expect(find.text('2 of 3 done'), findsOneWidget);
      expect(find.text('The plan is set'), findsOneWidget);
      expect(find.text('5 steps, from doors at 7:30 PM'), findsOneWidget);
      expect(find.text('Kabir is on the door'), findsOneWidget);
      expect(find.text('Practise the live screens'), findsOneWidget);
      expect(find.text('Plan for the night'), findsOneWidget);
      expect(find.text('Who can see and book'), findsOneWidget);
      expect(find.text('After the night'), findsOneWidget);
      expect(find.text('26/30'), findsOneWidget);
      expect(find.text('4 on the waitlist'), findsOneWidget);
      expect(find.text('Ticket sales'), findsOneWidget);
      expect(find.text('Cancel this event'), findsOneWidget);

      await tester.tap(find.text('Practise'));
      await tester.tap(find.text('Cancel this event'));
      expect(calls, [
        HostEventWorkspaceAction.practise,
        HostEventWorkspaceAction.cancel,
      ]);
    });

    testWidgets('the team row names who is on the door and opens the team', (
      tester,
    ) async {
      final calls = await pumpWorkspace(tester, workspaceReady());
      final row = find.byKey(const ValueKey<String>('host-event-team'));
      expect(
        find.descendant(of: row, matching: find.byIcon(CatchIcons.disclosure)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.byType(CatchAvatarRow)),
        findsNothing,
      );
      await tester.tap(row);
      expect(calls, [HostEventWorkspaceAction.team]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('nobody on the door is a step still to do', (tester) async {
      final calls = await pumpWorkspace(tester, workspaceReady(door: false));
      expect(find.text('Nobody is on the door yet'), findsOneWidget);
      expect(find.text('1 of 3 done'), findsOneWidget);
      await tester.tap(find.text('Add someone'));
      expect(calls, [HostEventWorkspaceAction.team]);
    });

    testWidgets('no plan offers to pick a format', (tester) async {
      final ready = workspaceReady();
      final calls = await pumpWorkspace(
        tester,
        HostEventWorkspaceState(
          status: ready.status,
          event: ready.event,
          plan: const CatchAsyncState.data(0),
          door: ready.door,
        ),
      );
      expect(find.text('No plan yet'), findsOneWidget);
      await tester.tap(find.text('Pick format'));
      expect(calls, [HostEventWorkspaceAction.plan]);
    });

    testWidgets('a plan or team that has not answered never reads as none', (
      tester,
    ) async {
      final ready = workspaceReady();
      await pumpWorkspace(
        tester,
        HostEventWorkspaceState(status: ready.status, event: ready.event),
      );
      expect(find.text('No plan yet'), findsNothing);
      expect(find.text('Plan for the night'), findsWidgets);
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.text('Nobody is on the door yet'), findsNothing);

      final calls = await pumpWorkspace(
        tester,
        HostEventWorkspaceState(
          status: ready.status,
          event: ready.event,
          plan: CatchAsyncState.error(StateError('plan')),
          door: CatchAsyncState.error(StateError('team')),
        ),
      );
      expect(find.text('No plan yet'), findsNothing);
      expect(find.text('Nobody is on the door yet'), findsNothing);
      expect(find.text('We couldn’t load the plan'), findsOneWidget);
      expect(find.text('We couldn’t load the team'), findsOneWidget);
      // What is unknown is not counted as undone.
      expect(find.textContaining('of 3 done'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('host-event-ready-plan')),
          matching: find.text('Try again'),
        ),
      );
      expect(calls, ['retry']);
    });

    testWidgets('missing and error', (tester) async {
      var calls = await pumpWorkspace(
        tester,
        const HostEventWorkspaceState(status: HostEventWorkspaceStatus.missing),
      );
      expect(find.text('This event isn’t here anymore'), findsOneWidget);
      await tester.tap(find.text('Back to events'));
      expect(calls, ['back']);
      calls = await pumpWorkspace(
        tester,
        HostEventWorkspaceState(
          status: HostEventWorkspaceStatus.error,
          error: _failure,
        ),
      );
      expect(find.text('We couldn’t load this event'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(calls, ['retry']);
    });
  });

  group('Guests', () {
    Future<List<Object>> pumpGuests(
      WidgetTester tester,
      HostEventGuestsState state,
      HostEventGuestList list,
    ) async {
      final calls = <Object>[];
      await _pump(
        tester,
        HostEventGuestsBody(
          state: state,
          list: list,
          onList: calls.add,
          onLetIn: (guest) => calls.add('let in ${guest.id}'),
          onOffer: (guest) => calls.add('offer ${guest.id}'),
          onMessageAll: () => calls.add('message'),
          onDownload: () => calls.add('download'),
          onRetry: () => calls.add('retry'),
          onShare: () => calls.add('share'),
        ),
      );
      return calls;
    }

    testWidgets('nobody booked offers to share the event', (tester) async {
      final calls = await pumpGuests(
        tester,
        HostEventGuestsState(
          status: HostEventGuestsStatus.ready,
          event: tonightEvent,
        ),
        HostEventGuestList.booked,
      );
      expect(find.text('Nobody has booked yet'), findsOneWidget);
      expect(find.text('Download the list'), findsNothing);
      await tester.tap(find.text('Share event'));
      expect(calls, ['share']);
    });

    testWidgets('booked shows the numbers, the lists with counts and the '
        'guests with their history', (tester) async {
      final calls = await pumpGuests(
        tester,
        guestsReady(),
        HostEventGuestList.booked,
      );
      expect(find.text('places left'), findsOneWidget);
      expect(find.text('Aanya Sharma'), findsOneWidget);
      expect(find.text('10 nights with you'), findsOneWidget);
      // New says it; the line under the name does not count to nothing.
      expect(find.text('0 nights with you'), findsNothing);
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Message all 2'), findsOneWidget);
      await tester.tap(find.text('Download the list'));
      await tester.tap(find.text('Asked'));
      expect(calls, ['download', HostEventGuestList.asked]);
    });

    testWidgets('asked lets in and waitlist offers', (tester) async {
      var calls = await pumpGuests(
        tester,
        guestsReady(),
        HostEventGuestList.asked,
      );
      await tester.tap(find.text('Let in'));
      expect(calls, ['let in u-zoya']);
      calls = await pumpGuests(
        tester,
        guestsReady(),
        HostEventGuestList.waitlist,
      );
      await tester.tap(find.text('Offer'));
      expect(calls, ['offer a-nikhil']);
    });

    testWidgets('an empty list says so', (tester) async {
      await pumpGuests(tester, guestsReady(), HostEventGuestList.cancelled);
      expect(find.text('Nobody has cancelled'), findsOneWidget);
    });

    testWidgets('Blocked from your events shows only with a callback and '
        'opens the list', (tester) async {
      await pumpGuests(tester, guestsReady(), HostEventGuestList.booked);
      expect(find.text('Blocked from your events'), findsNothing);

      var opened = 0;
      await _pump(
        tester,
        HostEventGuestsBody(
          state: guestsReady(),
          list: HostEventGuestList.booked,
          onList: (_) {},
          onLetIn: (_) {},
          onOffer: (_) {},
          onMessageAll: () {},
          onDownload: () {},
          onRetry: () {},
          onBlocked: () => opened++,
        ),
      );
      await tester.ensureVisible(find.text('Blocked from your events'));
      await tester.tap(find.text('Blocked from your events'));
      expect(opened, 1);
    });
  });

  group('Close out', () {
    testWidgets('shows who came and marks the unchecked', (tester) async {
      final marks = <String>[];
      await _pump(
        tester,
        HostEventCloseOutBody(
          state: closeOutReady(),
          marks: const {'a-neel': false},
          onMark: (attendee, came) => marks.add('${attendee.id} $came'),
          onRetry: () {},
        ),
      );
      expect(find.text('26 came'), findsOneWidget);
      expect(find.text('of 28 booked'), findsOneWidget);
      expect(find.textContaining('Check the 1 person'), findsOneWidget);
      expect(find.text('Ishaan Bose'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('host-event-close-out-a-ishaan'),
          ),
          matching: find.text('Came'),
        ),
      );
      expect(marks, ['a-ishaan true']);
    });

    testWidgets('loading', (tester) async {
      await _pump(
        tester,
        HostEventCloseOutBody(
          state: const HostEventCloseOutState.loading(),
          marks: const {},
          onMark: (_, _) {},
          onRetry: () {},
        ),
      );
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.text('Everyone who booked came'), findsNothing);
    });
  });

  group('Publish', () {
    testWidgets('published offers the link and the team, not itself', (
      tester,
    ) async {
      final calls = <HostEventVisibility>[];
      await _pump(
        tester,
        HostEventPublishBody(
          state: publishReady,
          onVisibility: calls.add,
          onRetry: () {},
        ),
      );
      expect(find.text('Everyone'), findsOneWidget);
      expect(find.text('People with the link'), findsOneWidget);
      expect(find.text('Only your team'), findsOneWidget);
      await tester.tap(find.text('Everyone'));
      await tester.tap(find.text('People with the link'));
      await tester.tap(find.text('Only your team'));
      expect(calls, [HostEventVisibility.link, HostEventVisibility.team]);
    });

    testWidgets('who can book saves on published and unpublished events', (
      tester,
    ) async {
      final modes = <HostEventBookingMode>[];
      final switches = <bool>[];
      // Without canChangeBooking (a cancelled event) the choice is inert.
      await _pump(
        tester,
        HostEventPublishBody(
          state: publishReady,
          onVisibility: (_) {},
          onBookingMode: modes.add,
          onShowGuestList: switches.add,
          onRetry: () {},
        ),
      );
      await tester.tap(find.text('Ask first'));
      expect(modes, isEmpty);
      await tester.tap(
        find.byKey(const ValueKey<String>('host-event-publish-guest-list')),
      );
      expect(switches, [false]);

      for (final published in [true, false]) {
        modes.clear();
        await _pump(
          tester,
          HostEventPublishBody(
            state: HostEventPublishState(
              status: HostEventPublishStatus.ready,
              published: published,
              canPublish: true,
              setupRevision: 2,
              canChangeBooking: true,
            ),
            onVisibility: (_) {},
            onBookingMode: modes.add,
            onRetry: () {},
          ),
        );
        await tester.tap(find.text('Ask first'));
        await tester.tap(find.text('Followers first'));
        expect(modes, [
          HostEventBookingMode.askFirst,
          HostEventBookingMode.followersFirst,
        ]);
      }
    });

    testWidgets('not written yet', (tester) async {
      await _pump(
        tester,
        HostEventPublishBody(
          state: const HostEventPublishState(
            status: HostEventPublishStatus.missing,
          ),
          onVisibility: (_) {},
          onRetry: () {},
        ),
      );
      expect(find.text('Getting this event ready'), findsOneWidget);
    });
  });

  group('Plan', () {
    testWidgets('shows the format, the run of show and the options', (
      tester,
    ) async {
      final changed = <Object>[];
      final state = planReady();
      await _pump(
        tester,
        HostEventPlanBody(
          state: state,
          options: state.options,
          onOption: (option, on) => changed.add('${option.name} $on'),
          onRetry: () {},
        ),
      );
      expect(find.text('Trivia · ${Brand.name} prepares'), findsOneWidget);
      expect(find.text('Run of show'), findsOneWidget);
      expect(find.text(state.steps.first.step.title), findsOneWidget);
      expect(find.text('On the night'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('host-event-plan-introductions'),
          ),
          matching: find.byType(CatchToggleInput),
        ),
      );
      expect(changed, hasLength(1));
    });

    testWidgets('no plan yet', (tester) async {
      await _pump(
        tester,
        HostEventPlanBody(
          state: const HostEventPlanState(status: HostEventPlanStatus.noPlan),
          options: const {},
          onOption: (_, _) {},
          onRetry: () {},
        ),
      );
      expect(find.text('No plan for this night yet'), findsOneWidget);
    });
  });

  group('Defaults', () {
    testWidgets('pending and error', (tester) async {
      await _pump(
        tester,
        HostEventDefaultsBody(
          state: const HostEventDefaultsState(
            status: HostEventDefaultsStatus.missing,
          ),
          onRetry: () {},
        ),
      );
      expect(find.text('Setting up your defaults'), findsOneWidget);
      await _pump(
        tester,
        HostEventDefaultsBody(
          state: HostEventDefaultsState(
            status: HostEventDefaultsStatus.error,
            error: _failure,
          ),
          onRetry: () {},
        ),
      );
      expect(find.text('We couldn’t load your defaults'), findsOneWidget);
    });

    testWidgets('tickets, refunds and messages save on change', (tester) async {
      final saved = <ManagerEventSetupPreferences>[];
      await _pump(
        tester,
        HostEventDefaultsBody(
          state: const HostEventDefaultsState(
            status: HostEventDefaultsStatus.ready,
            preferences: ManagerEventSetupPreferences(
              startingPriceMinor: 49900,
              places: 32,
              refundPolicy: 'flexible',
              askedAtBooking: ['food'],
            ),
          ),
          onChange: saved.add,
          onRetry: () {},
        ),
      );
      expect(find.text('₹499'), findsOneWidget);
      // Nothing uses the booking questions yet, so they stay off the page.
      expect(find.text('1 question'), findsNothing);
      await tester.tap(find.text('No refunds'));
      await tester.tap(
        find.byKey(const ValueKey<String>('host-event-defaults-ask')),
      );
      expect(saved.map((next) => next.refundPolicy), ['strict', 'flexible']);
      expect(saved.last.bookingMode, 'askFirst');
      expect(saved.last.places, 32);
    });
  });

  group('Rehearsal', () {
    testWidgets('running shows the badge, the steps and the actions', (
      tester,
    ) async {
      final calls = <String>[];
      final state = rehearsalReady();
      await _pump(
        tester,
        HostRehearsalBody(
          state: state,
          onOpenDoor: () => calls.add('door'),
          onEnd: () => calls.add('end'),
          onRetry: () {},
        ),
        theme: CatchThemeMode.night,
      );
      expect(
        find.text('Practice · nothing is sent or charged'),
        findsOneWidget,
      );
      expect(find.text('Run tonight before it happens.'), findsOneWidget);
      expect(find.text(state.steps[1].step.title), findsOneWidget);
      await tester.tap(find.text('Open the practice door'));
      await tester.tap(find.text('End rehearsal'));
      expect(calls, ['door', 'end']);
    });

    testWidgets('ended hides the actions', (tester) async {
      await _pump(
        tester,
        HostRehearsalBody(
          state: const HostRehearsalState(status: HostRehearsalStatus.ended),
          onOpenDoor: () {},
          onEnd: () {},
          onRetry: () {},
        ),
        theme: CatchThemeMode.night,
      );
      expect(find.text('This rehearsal is over.'), findsOneWidget);
      expect(find.text('End rehearsal'), findsNothing);
    });
  });
}
