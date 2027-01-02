import 'package:catch_host_app/programs/planner/program_body.dart';
import 'package:catch_host_app/programs/planner/program_branding_body.dart';
import 'package:catch_host_app/programs/planner/program_live_board_body.dart';
import 'package:catch_host_app/programs/planner/program_message_body.dart';
import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/programs_home_body.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/host_events_program_row.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_board_fixtures.dart';
import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/staff_live_fixtures.dart';
import 'planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  test('planned messages read each plan and which one is next', () {
    expect(plannerMessages.messages.map((m) => m.momentId), [
      'save-date',
      'reply-chase',
      'itinerary',
      'sangeet-reminder',
    ]);
    expect(plannerMessages.next?.momentId, 'itinerary');
    expect(plannerMessages.plannedCount, 2);
    final reminder = plannerMessages.messages.singleWhere(
      (message) => message.momentId == 'sangeet-reminder',
    );
    expect(reminder.offsetMinutes, -120);
    expect(reminder.anchorKind, ProgramMessageAnchorKind.function);
    expect(reminder.anchorId, 'sangeet');
    expect(plannerMessages.messages.first.state, ProgramMessageState.sent);
  });

  test('a draft becomes the upsert initiation, audience and anchor', () {
    const draft = ProgramMessageDraft(
      anchorKind: ProgramMessageAnchorKind.function,
      anchorId: 'sangeet',
      offsetMinutes: -30,
      scheduledAt: null,
      audience: ProgramMessageAudience.comingOrMaybe,
      template: ProgramMessageTemplate.getReady,
      name: 'Get ready',
    );
    expect(draft.initiationJson(), {
      'kind': 'anchored',
      'anchorKind': 'functionStart',
      'anchorId': 'sangeet',
      'offsetMinutes': -30,
    });
    expect(draft.audienceJson()['rsvp'], ['attending', 'maybe']);
    expect(draft.anchorJson(), {'kind': 'function', 'id': 'sangeet'});
  });

  test('a reminder follows the reply-by date and stays readable as a date', () {
    const draft = ProgramMessageDraft(
      anchorKind: ProgramMessageAnchorKind.deadline,
      anchorId: null,
      offsetMinutes: -5159,
      scheduledAt: null,
      audience: ProgramMessageAudience.notReplied,
      template: ProgramMessageTemplate.rsvpReminder,
      name: '',
    );
    expect(draft.isComplete, isTrue);
    expect(draft.initiationJson(), {
      'kind': 'anchored',
      'anchorKind': 'rsvpDeadline',
      'anchorId': null,
      'offsetMinutes': -5159,
    });
    // App versions from before this kind read only function, flight and date.
    expect(draft.anchorJson(), {'kind': 'date', 'id': null});
    // The date ends at 11:59 PM, so every choice goes out at 10 AM.
    for (final offset in programDeadlineMessageOffsets) {
      final at = DateTime(2026, 12, 10, 23, 59).add(Duration(minutes: offset));
      expect((at.hour, at.minute), (10, 0));
    }
  });

  testWidgets('tying a message to the reply-by date fits its lead time', (
    tester,
  ) async {
    ProgramMessageDraft? changed;
    Future<void> pump({required bool hasReplyBy}) => pumpPlannerBody(
      tester,
      HostProgramMessageBody(
        draft: const ProgramMessageDraft(
          anchorKind: ProgramMessageAnchorKind.date,
          anchorId: null,
          offsetMinutes: -1440,
          scheduledAt: null,
          audience: ProgramMessageAudience.notReplied,
          template: ProgramMessageTemplate.rsvpReminder,
          name: '',
        ),
        functions: plannerState.functions,
        flights: const [],
        hostName: 'Meher',
        hasSender: true,
        hasReplyBy: hasReplyBy,
        onChanged: (draft) => changed = draft,
        today: plannerNow,
      ),
    );
    final tie = find.byKey(const ValueKey('host-programme-message-tie'));
    await pump(hasReplyBy: false);
    await tester.tap(tie);
    await pumpFeatureUi(tester);
    expect(find.text('A flight'), findsOneWidget);
    expect(find.text('The reply-by date'), findsNothing);
    await tester.tap(find.text('A flight'));
    await pumpFeatureUi(tester);
    await pump(hasReplyBy: true);
    await tester.tap(tie);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('The reply-by date'));
    await pumpFeatureUi(tester);
    expect(changed?.anchorKind, ProgramMessageAnchorKind.deadline);
    expect(programDeadlineMessageOffsets, contains(changed?.offsetMinutes));
  });

  test('guests of a function never become every household', () {
    ProgramMessageDraft draft({
      ProgramMessageAnchorKind kind = ProgramMessageAnchorKind.flight,
      ProgramMessageAudience audience = ProgramMessageAudience.coming,
      String? guestsOf,
    }) => ProgramMessageDraft(
      anchorKind: kind,
      anchorId: 'leg-1',
      offsetMinutes: 0,
      scheduledAt: DateTime(2026, 12, 12, 10),
      audience: audience,
      template: ProgramMessageTemplate.transportReady,
      name: '',
      audienceFunctionId: guestsOf,
    );
    // Without a function it cannot be saved.
    expect(draft().isComplete, isFalse);
    expect(draft(kind: ProgramMessageAnchorKind.date).isComplete, isFalse);
    final sangeet = draft(guestsOf: 'sangeet');
    expect(sangeet.isComplete, isTrue);
    expect(sangeet.audienceJson(), {
      'kind': 'functionGuests',
      'functionId': 'sangeet',
      'rsvp': ['attending'],
      'householdDedupe': true,
      'travelTimeLead': false,
    });
    expect(draft(audience: ProgramMessageAudience.everyone).isComplete, isTrue);
    // Tied to its function, the cars message follows each hotel's distance.
    expect(
      draft(
        kind: ProgramMessageAnchorKind.function,
      ).audienceJson()['travelTimeLead'],
      isTrue,
    );
  });

  testWidgets('a flight message asks whose guests get it', (tester) async {
    ProgramMessageDraft? changed;
    Future<void> pump(ProgramMessageDraft draft) => pumpPlannerBody(
      tester,
      HostProgramMessageBody(
        draft: draft,
        functions: plannerState.functions,
        flights: const [('leg-1', '6E 204 · Shah family')],
        hostName: 'Aditi and Kabir',
        hasSender: true,
        onChanged: (draft) => changed = draft,
        today: plannerNow,
      ),
    );
    await pump(
      const ProgramMessageDraft(
        anchorKind: ProgramMessageAnchorKind.function,
        anchorId: 'sangeet',
        offsetMinutes: -30,
        scheduledAt: null,
        audience: ProgramMessageAudience.coming,
        template: ProgramMessageTemplate.transportReady,
        name: '',
      ),
    );
    expect(
      find.byKey(const ValueKey('host-programme-message-by-hotel')),
      findsOneWidget,
    );
    expect(find.textContaining('goes out even at night'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-programme-message-tie')));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('A flight'));
    await pumpFeatureUi(tester);
    // The guests stay the Sangeet's.
    expect(changed?.guestsFunctionId, 'sangeet');
    await pump(changed!);
    expect(find.text('Guests coming to a function'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('host-programme-message-guests-of')),
      findsOneWidget,
    );
  });

  testWidgets('planned messages show state badges and open a message', (
    tester,
  ) async {
    String? opened;
    var planned = 0;
    await pumpPlannerBody(
      tester,
      HostProgramMessagesBody(
        status: HostProgramStatus.ready,
        messages: plannerMessages,
        functions: plannerState.functions,
        hotels: const [],
        onOpen: (message) => opened = message.momentId,
        onPlan: () => planned++,
        onReadyMade: (_) {},
        onLateArrivals: () {},
        now: DateTime(2020),
        onRetry: () {},
      ),
    );
    expect(find.text('Save the date'), findsOneWidget);
    expect(find.textContaining('Sent to 118'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    await tester.tap(find.text('Sangeet tonight'));
    expect(opened, 'sangeet-reminder');
    await tester.tap(find.text('Plan a message'));
    expect(planned, 1);
  });

  testWidgets('the workspace tile names the next message', (tester) async {
    var seeAll = 0;
    await pumpPlannerBody(
      tester,
      HostProgramBody(
        state: plannerState,
        onOpenFunction: (_) {},
        onAddFunction: () {},
        onWaiting: () {},
        onRetry: () {},
        messages: plannerMessages,
        onMessages: () => seeAll++,
      ),
    );
    expect(find.text('Next: The itinerary, on 5 December'), findsOneWidget);
    expect(find.text('2 planned'), findsOneWidget);
    await tester.tap(find.text('Next: The itinerary, on 5 December'));
    expect(seeAll, 1);
  });

  testWidgets('the message editor offers lead times and audiences', (
    tester,
  ) async {
    ProgramMessageDraft? changed;
    await pumpPlannerBody(
      tester,
      HostProgramMessageBody(
        draft: const ProgramMessageDraft(
          anchorKind: ProgramMessageAnchorKind.function,
          anchorId: 'sangeet',
          offsetMinutes: -1440,
          scheduledAt: null,
          audience: ProgramMessageAudience.everyone,
          template: ProgramMessageTemplate.functionStarting,
          name: '',
        ),
        functions: plannerState.functions,
        flights: const [],
        hostName: 'Aditi and Kabir',
        hasSender: false,
        onChanged: (draft) => changed = draft,
        today: plannerNow,
      ),
    );
    expect(
      find.text('Connect a WhatsApp number first. Then you can plan messages.'),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('host-programme-message-offset')),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey<Object?>(-120)));
    await pumpFeatureUi(tester);
    expect(changed?.offsetMinutes, -120);
    await tester.tap(find.text('Guests coming to it'));
    expect(changed?.audience, ProgramMessageAudience.coming);
    expect(find.byType(HostProgramMessageBody), findsOneWidget);
    expect(
      find.byKey(const ValueKey('host-programme-message-function')),
      findsOneWidget,
    );
  });

  testWidgets('the live board shows the function on now and open alerts', (
    tester,
  ) async {
    final actions = <ProgramAlertAction>[];
    var all = 0;
    await pumpPlannerBody(
      tester,
      HostProgramLiveBoardBody(
        status: HostProgramStatus.ready,
        board: staffLiveBoard(),
        onRetry: () {},
        onAction: (_, action) => actions.add(action),
        onAllAlerts: () => all++,
      ),
    );
    expect(find.text('Checked in: 184 of 266'), findsOneWidget);
    expect(find.text('Dinner opens'), findsOneWidget);
    expect(find.text('82 still to come'), findsOneWidget);
    // The morning's function is over.
    expect(find.text('Haldi'), findsNothing);
    // What needs an answer stands before the travel counts.
    expect(
      tester.getTopLeft(find.text('Needs you')).dy,
      lessThan(tester.getTopLeft(find.text('Travel and hotels')).dy),
    );
    expect(
      find.text('A car has waited 20 minutes at the airport'),
      findsNothing,
    );
    await tester.tap(find.text('I’ll take it'));
    expect(actions, [ProgramAlertAction.claim]);
    await tester.tap(find.text('All alerts'));
    expect(all, 1);
  });

  testWidgets('a failed answer is said over its alert, and goes with it', (
    tester,
  ) async {
    Future<void> pump(String failed) => pumpPlannerBody(
      tester,
      HostProgramLiveBoardBody(
        status: HostProgramStatus.ready,
        board: staffLiveBoard(),
        failedAlertId: failed,
        onRetry: () {},
        onAction: (_, _) {},
        onAllAlerts: () {},
      ),
    );
    final failure = find.byKey(const ValueKey('host-programme-alert-failure'));
    await pump(staffLiveBoard().open.last.alertId);
    expect(failure, findsOneWidget);
    // Someone else has settled that alert since.
    await pump('settled');
    expect(failure, findsNothing);
  });

  testWidgets('a photo that did not upload says so at its button', (
    tester,
  ) async {
    await pumpPlannerBody(
      tester,
      HostProgramBrandingBody(
        program: plannerBrandedProgram,
        branding: plannerBrandedProgram.branding,
        showCredit: true,
        coverError: 'It did not upload',
        onChanged: (_) {},
        onShowCredit: (_) {},
        onChangeCover: () {},
      ),
    );
    final button = find.byKey(const ValueKey('host-programme-branding-cover'));
    final said = tester.getRect(find.text('It did not upload'));
    expect(said.bottom, lessThan(tester.getRect(button).top));
    expect(
      said.top,
      greaterThan(tester.getRect(find.text('Cover photo')).bottom),
    );
  });

  test('branding reads its default and the stored look', () {
    expect(ProgramBranding.fromMap(null).color, ProgramBrandColor.rani);
    expect(plannerBrandedProgram.branding.color, ProgramBrandColor.marigold);
    expect(plannerBrandedProgram.branding.creditLine, 'Meher Shah Weddings');
  });

  test('every brand color is named after the color it is drawn in', () {
    final l10n = AppLocalizationsEn();
    expect(
      {
        for (final color in ProgramBrandColor.values)
          programBrandFormat(color): hostProgramBrandColorLabel(l10n, color),
      },
      {
        CatchFormat.nightsOut: 'Rani pink',
        CatchFormat.dinner: 'Rose',
        CatchFormat.courts: 'Mehndi green',
        CatchFormat.games: 'Haldi yellow',
        CatchFormat.run: 'Marigold',
      },
    );
  });

  testWidgets('branding picks a colour and hides the credit', (tester) async {
    ProgramBranding? changed;
    bool? shown;
    var cover = false;
    await pumpPlannerBody(
      tester,
      HostProgramBrandingBody(
        program: plannerBrandedProgram,
        branding: plannerBrandedProgram.branding,
        showCredit: true,
        onChanged: (value) => changed = value,
        onShowCredit: (value) => shown = value,
        onChangeCover: () => cover = true,
      ),
    );
    expect(find.text('Planned by Meher Shah Weddings'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-branding-color')),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Haldi yellow'));
    await pumpFeatureUi(tester);
    expect(changed?.color, ProgramBrandColor.rose);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-branding-show')),
    );
    expect(shown, isFalse);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-branding-cover')),
    );
    expect(cover, isTrue);
  });

  testWidgets('the planner home says how each programme stands and opens it', (
    tester,
  ) async {
    String? opened;
    await pumpPlannerBody(
      tester,
      HostProgramsHomeBody(
        status: HostProgramsHomeStatus.ready,
        programs: plannerOverview,
        now: plannerNow,
        createLabel: 'New program',
        onCreate: () {},
        onOpen: (row) => opened = row.programId,
        onRetry: () {},
      ),
    );
    expect(
      find.text('312 guests · 72% replied · 196 flying in'),
      findsOneWidget,
    );
    expect(find.text('In 45 days'), findsOneWidget);
    await tester.tap(find.text('Sana and Imran’s wedding'));
    expect(opened, 'sana-imran');
  });

  testWidgets('with no programmes the home offers to start one', (
    tester,
  ) async {
    var created = 0;
    await pumpPlannerBody(
      tester,
      HostProgramsHomeBody(
        status: HostProgramsHomeStatus.ready,
        programs: const [],
        now: plannerNow,
        createLabel: 'New program',
        onCreate: () => created++,
        onOpen: (_) {},
        onRetry: () {},
      ),
    );
    await tester.tap(find.text('New program'));
    expect(created, 1);
  });

  testWidgets('the events row shows guests, flights and replies', (
    tester,
  ) async {
    await pumpPlannerBody(
      tester,
      HostEventsProgramRow(program: plannerOverview.first),
    );
    expect(
      find.textContaining(
        '5 functions · 312 guests · 196 flying in · 72% replied',
      ),
      findsOneWidget,
    );
  });
}
