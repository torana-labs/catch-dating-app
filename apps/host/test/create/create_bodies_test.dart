import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/create/create_basics_body.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_plan_body.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_share_body.dart';
import 'package:catch_host_app/create/create_tickets_body.dart';
import 'package:catch_host_app/create/create_when_body.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_host_app/create/widgets/create_editor_rail.dart';
import 'package:catch_host_app/create/widgets/edit_event_policy_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _today = DateTime(2026, 10, 27);
final l10n = AppLocalizationsEn();

CreateFlowState _state({
  EventDraft? draft,
  Set<CreateProblem> problems = const {},
  String? eventId,
  bool canAddPhotos = false,
  bool published = false,
  CreateStep step = CreateStep.basics,
}) => CreateFlowState(
  organizer: buildOrganizer(name: 'Lantern Lane Social'),
  draft:
      draft ??
      EventDraft(id: 'draft-1', organizerId: 'club-1', savedAt: _today),
  problems: problems,
  eventId: eventId,
  canAddPhotos: canAddPhotos,
  published: published,
  step: step,
);

/// Policy callbacks that note the format chosen and the code typed.
CreatePolicyHandlers _policy([List<Object>? calls]) => CreatePolicyHandlers(
  onAdmission: (value) => calls?.add(value),
  onInviteCode: (value) => calls?.add('invite:$value'),
  onCohortCaps: (_) {},
  onMaxMen: (_) {},
  onMaxWomen: (_) {},
  onDemandPricing: (_) {},
  onDemandStep: (_) {},
  onDemandMax: (_) {},
  onEarlyBird: (value) => calls?.add('earlyBird:$value'),
  onEarlyBirdStep: (value) => calls?.add('step:$value'),
  onEarlyBirdPlaces: (value) => calls?.add('places:$value'),
  onEarlyBirdMax: (value) => calls?.add('max:$value'),
  onAgeRange: (_, _) {},
  onCancellationPolicy: (_) {},
);

final _trivia = EventDraft(
  id: 'draft-1',
  organizerId: 'club-1',
  savedAt: _today,
  name: 'Tuesday Trivia Night',
  activityKind: 'pubQuiz',
  description: 'Six rounds, teams of four made up on the night.',
  eventLocalDate: '2026-10-27',
  eventLocalStartTime: '19:30',
  durationMinutes: 150,
  meetingPoint: 'Harbour Room',
  meetingLocationAddress: 'Chimbai Road, Bandra West',
  startingPointLat: 19.06,
  startingPointLng: 72.83,
  price: '499',
  capacity: '30',
);

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  Size? size,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size ?? const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: CatchRoot(
        child: CatchScreen(body: CatchPageBody(child: body)),
      ),
    ),
  );
  await tester.pump();
}

/// Opens the row that holds who can come, the terms and the waitlist.
Future<void> _openTerms(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const ValueKey<String>('create-terms')),
      matching: find.text(l10n.hostCreateWhoCanCome),
    ),
  );
  await tester.pump();
}

void main() {
  group('the basics', () {
    Widget body(CreateFlowState state, {List<Object>? calls}) =>
        CreateBasicsBody(
          state: state,
          onName: (value) => calls?.add('name:$value'),
          onFormat: (value) => calls?.add(value),
          onDescription: (_) {},
          onDistance: (value) => calls?.add('distance:$value'),
          onPace: (value) => calls?.add('pace:$value'),
          onAddPhoto: () => calls?.add('photo'),
        );

    testWidgets('offers the six formats and the chosen one note', (
      tester,
    ) async {
      final calls = <Object>[];
      await _pump(tester, body(_state(draft: _trivia), calls: calls));

      for (final format in CreateFormat.values) {
        expect(
          find.text(l10n.hostCreateFormatLabel(format: format.name)),
          findsOneWidget,
        );
      }
      expect(
        find.text(l10n.hostCreateFormatNote(format: CreateFormat.quiz.name)),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('create-distance')), findsNothing);
      await tester.tap(
        find.text(l10n.hostCreateFormatLabel(format: CreateFormat.run.name)),
      );
      expect(calls, [CreateFormat.run]);
    });

    testWidgets('adds what is included and accessibility when asked', (
      tester,
    ) async {
      final calls = <Object>[];
      await _pump(
        tester,
        CreateBasicsBody(
          state: _state(draft: _trivia.copyWith(included: 'One drink')),
          onName: (_) {},
          onFormat: (_) {},
          onDescription: (_) {},
          onDistance: (_) {},
          onPace: (_) {},
          onAddPhoto: () {},
          onIncluded: (value) => calls.add('included:$value'),
          onAccessibility: (value) => calls.add('access:$value'),
        ),
      );
      expect(find.text(l10n.hostsEventGuestDetailsTitle), findsOneWidget);
      expect(find.text('One drink'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byKey(CreateEventFormKeys.accessibility),
          matching: find.byType(EditableText),
        ),
        'Step-free entrance',
      );
      expect(calls, ['access:Step-free entrance']);
    });

    testWidgets('leaves the guest details off without their callbacks', (
      tester,
    ) async {
      await _pump(tester, body(_state(draft: _trivia)));
      expect(find.byKey(CreateEventFormKeys.included), findsNothing);
    });

    testWidgets(
      'something else asks its name, how it runs and what to record',
      (tester) async {
        final calls = <Object>[];
        Widget kind(EventDraft draft) => CreateBasicsBody(
          state: _state(draft: draft),
          onName: (_) {},
          onFormat: (_) {},
          onDescription: (_) {},
          onDistance: (_) {},
          onPace: (_) {},
          onAddPhoto: () {},
          onKindName: calls.add,
          onRunStyle: calls.add,
          onResult: calls.add,
        );
        const name = ValueKey('create-kind-name');
        const places = ValueKey('create-result-rank');
        await _pump(tester, kind(_trivia));
        expect(find.byKey(name), findsNothing);

        final open = _trivia.copyWith(
          activityKind: 'openActivity',
          interactionModel: 'openFormat',
        );
        await _pump(tester, kind(open));
        expect(find.byKey(name), findsOneWidget);
        // Nobody is put in groups, so there is nobody to record results for.
        expect(find.byKey(places), findsNothing);
        final teams = find.byKey(
          const ValueKey('create-run-style-teamRotations'),
        );
        await tester.ensureVisible(teams);
        await tester.tap(teams);

        await _pump(
          tester,
          kind(open.copyWith(interactionModel: 'teamRotations')),
        );
        expect(
          find.text(l10n.hostCreateResultNote(result: 'score')),
          findsOneWidget,
        );
        await tester.ensureVisible(find.byKey(places));
        await tester.tap(find.byKey(places));
        expect(calls, [
          EventInteractionModel.teamRotations,
          EventSuccessUnitOutcome.rank,
        ]);
      },
    );

    testWidgets('a social run adds distance and pace', (tester) async {
      await _pump(
        tester,
        body(_state(draft: _trivia.copyWith(activityKind: 'socialRun'))),
      );
      expect(find.byKey(const ValueKey('create-distance')), findsOneWidget);
      expect(find.text(l10n.hostCreatePace), findsOneWidget);
    });

    testWidgets('names what is missing on its fields', (tester) async {
      await _pump(
        tester,
        body(_state(problems: {CreateProblem.name, CreateProblem.format})),
      );
      expect(find.text(l10n.hostCreateNameNeeded), findsOneWidget);
      expect(find.text(l10n.hostCreateFormatNeeded), findsOneWidget);
    });

    testWidgets('photos can be picked before there is an event', (
      tester,
    ) async {
      final calls = <Object>[];
      await _pump(tester, body(_state(), calls: calls));
      await tester.tap(find.byKey(const ValueKey('create-add-photo')));
      expect(calls, ['photo']);

      // A saved event takes photos once it has been read.
      await _pump(tester, body(_state(eventId: 'event-1'), calls: calls));
      await tester.tap(find.byKey(const ValueKey('create-add-photo')));
      expect(calls, ['photo']);
      await _pump(
        tester,
        body(_state(eventId: 'event-1', canAddPhotos: true), calls: calls),
      );
      await tester.tap(find.byKey(const ValueKey('create-add-photo')));
      expect(calls, ['photo', 'photo']);
    });

    testWidgets('what the event needs comes before what it can do without', (
      tester,
    ) async {
      await _pump(
        tester,
        body(_state(draft: _trivia.copyWith(activityKind: 'socialRun'))),
      );
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      final order = [
        for (final key in [
          'create-name',
          'create-format-run',
          'create-distance',
          'create-add-photo',
          'create-description',
        ])
          top(key),
      ];
      expect(order, [...order]..sort());
    });

    testWidgets('no format picked says nothing about what one changes', (
      tester,
    ) async {
      await _pump(tester, body(_state()));
      expect(
        find.text(l10n.hostCreateFormatNote(format: CreateFormat.quiz.name)),
        findsNothing,
      );
    });

    testWidgets('guest information waits behind one row', (tester) async {
      await _pump(
        tester,
        CreateBasicsBody(
          state: _state(draft: _trivia),
          onName: (_) {},
          onFormat: (_) {},
          onDescription: (_) {},
          onDistance: (_) {},
          onPace: (_) {},
          onAddPhoto: () {},
          onIncluded: (_) {},
          onAccessibility: (_) {},
        ),
      );
      expect(find.byKey(CreateEventFormKeys.included), findsNothing);
      expect(find.text(l10n.hostCreateGuestDetailsNote), findsOneWidget);
      await tester.tap(find.text(l10n.hostsEventGuestDetailsTitle));
      await tester.pump();
      expect(find.byKey(CreateEventFormKeys.included), findsOneWidget);
      expect(find.byKey(CreateEventFormKeys.accessibility), findsOneWidget);
    });
  });

  group('when and where', () {
    Widget body(
      CreateFlowState state, {
      List<Object>? calls,
      bool enableNetworkTiles = true,
    }) => CreateWhenBody(
      state: state,
      today: _today,
      onDate: (day) => calls?.add(day),
      onPickDate: () => calls?.add('calendar'),
      onStart: () => calls?.add('start'),
      onEnd: () => calls?.add('end'),
      onMultiDay: (on) => calls?.add('more than one day: $on'),
      onEndDate: () => calls?.add('end date'),
      onPlace: () => calls?.add('place'),
      onDirections: (_) {},
      enableNetworkTiles: enableNetworkTiles,
    );

    testWidgets('shows three weeks, the times and the place', (tester) async {
      final calls = <Object>[];
      await _pump(tester, body(_state(draft: _trivia), calls: calls));

      expect(
        find.text(l10n.hostCreateDateRange(from: 'Oct', to: 'Nov')),
        findsOneWidget,
      );
      expect(find.textContaining('7:30'), findsOneWidget);
      expect(find.textContaining('10:00'), findsOneWidget);
      expect(find.text('Harbour Room'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('create-pick-date')));
      await tester.tap(find.byKey(const ValueKey('create-day-28')));
      expect(calls, ['calendar', DateTime(2026, 10, 28)]);
    });

    testWidgets('asks if it runs over more days before asking for the date', (
      tester,
    ) async {
      final calls = <Object>[];
      final multiDay = find.byKey(const ValueKey('create-multi-day'));
      final endDate = find.byKey(const ValueKey('create-end-date'));
      await _pump(tester, body(_state(draft: _trivia), calls: calls));
      expect(endDate, findsNothing);
      await tester.tap(multiDay);

      final weekend = _trivia.copyWith(
        durationMinutes: _trivia.durationMinutes + Duration.minutesPerDay,
      );
      await _pump(tester, body(_state(draft: weekend), calls: calls));
      await tester.tap(endDate);
      expect(calls, ['more than one day: true', 'end date']);

      // Neither is asked before there is a date and a start.
      await _pump(tester, body(_state()));
      expect(multiDay, findsNothing);
      expect(endDate, findsNothing);
    });

    testWidgets('fits 320 wide at double text: the dates sit over the '
        'button, days widen and nothing overflows', (tester) async {
      final directions = find.byKey(const ValueKey('create-directions'));
      final day = find.byKey(const ValueKey('create-day-28'));
      await _pump(tester, body(_state(draft: _trivia)));
      expect(tester.getSize(day).width, 48);
      expect(tester.widget<CatchField>(directions).maxLines, 1);

      await _pump(
        tester,
        body(_state(draft: _trivia), enableNetworkTiles: false),
        size: const Size(320, 2400),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(day).width, 96);
      expect(
        tester.getRect(find.byKey(const ValueKey('create-pick-date'))).top,
        greaterThanOrEqualTo(
          tester
              .getRect(
                find.text(l10n.hostCreateDateRange(from: 'Oct', to: 'Nov')),
              )
              .bottom,
        ),
      );
      expect(tester.widget<CatchField>(directions).maxLines, isNull);
    });

    testWidgets('asks for a date and a start, and a place to pick', (
      tester,
    ) async {
      await _pump(
        tester,
        body(_state(problems: {CreateProblem.date, CreateProblem.start})),
      );
      expect(find.text(l10n.hostCreateDateNeeded), findsNWidgets(2));
      expect(find.text(l10n.hostCreateStartNeeded), findsOneWidget);
      expect(find.text(l10n.hostCreatePickPlace), findsOneWidget);
    });
  });

  group('tickets', () {
    Widget body(CreateFlowState state, {List<Object>? calls}) =>
        CreateTicketsBody(
          state: state,
          onSellElsewhere: (_) {},
          onPrice: (_) {},
          onPlaces: (_) {},
          policy: _policy(calls),
        );

    testWidgets('the price and places fit a phone at double text, new or '
        'saved', (tester) async {
      final event = buildEvent(priceInPaise: 49900);
      final saved = _state(draft: editDraftFromEvent(event, savedAt: _today))
          .copyWith(
            edit: CreateEditFacts(
              event: event,
              scheduleLocked: false,
              policyLocked: false,
            ),
          );
      for (final state in [_state(draft: _trivia), saved]) {
        await _pump(
          tester,
          body(state),
          size: const Size(375, 4000),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        final price = tester.getRect(find.text(l10n.hostCreatePricePerPlace));
        final stepper = tester.getRect(find.byType(CatchStepperField));
        // Both stay on the screen, the places box whole.
        expect(price.left, greaterThanOrEqualTo(0));
        expect(stepper.right, lessThanOrEqualTo(375));
      }
    });

    testWidgets('selling on Catch shows price, places, terms and payouts', (
      tester,
    ) async {
      final calls = <Object>[];
      await _pump(tester, body(_state(draft: _trivia), calls: calls));
      expect(find.text(l10n.hostCreatePricePerPlace), findsOneWidget);
      expect(find.text(l10n.hostCreatePlaces), findsOneWidget);
      expect(find.text(l10n.hostCreatePayoutNotice), findsOneWidget);
      // The terms are one row that says how they stand.
      expect(find.byKey(CreateEventFormKeys.minAge), findsNothing);
      expect(
        find.textContaining(EventAdmissionPreset.openCapacity.title(l10n)),
        findsOneWidget,
      );
      expect(find.textContaining('Waitlist on'), findsOneWidget);
      await _openTerms(tester);
      // A paid event chooses its cancellation policy.
      expect(
        find.text(l10n.hostsEditHostedEventScreenLabelCancellationPolicy),
        findsOneWidget,
      );
      expect(find.byKey(CreateEventFormKeys.cohortCapsToggle), findsOneWidget);
      expect(find.byKey(CreateEventFormKeys.minAge), findsOneWidget);
      // Every admission format, not just open and invite only.
      await tester.tap(
        find.text(l10n.hostsEditHostedEventScreenLabelAdmissionFormat),
      );
      await pumpFeatureUi(tester);
      for (final preset in EventAdmissionPreset.values) {
        expect(find.text(preset.title(l10n)), findsWidgets);
      }
      await tester.tap(
        find.text(EventAdmissionPreset.balancedSingles.title(l10n)),
      );
      expect(calls, [EventAdmissionPreset.balancedSingles]);
    });

    testWidgets('the fee note names the organizer\'s own free days', (
      tester,
    ) async {
      HostTrialStatus trial(
        HostTrialState state, {
        int? days,
        int? daysLeft,
        DateTime? startsAt,
      }) => HostTrialStatus(
        state: state,
        startsAt: startsAt,
        endsAt: null,
        daysLeft: daysLeft,
        days: days,
      );
      final starts = DateTime(2026, 11, 3);
      final cases = <HostTrialStatus?, String>{
        // A founding host's 90 days, before the first event.
        trial(HostTrialState.notStarted, days: 90): l10n
            .hostCreatePayoutNoticeNotStarted(days: 90),
        trial(HostTrialState.active, days: 30, daysLeft: 12): l10n
            .hostCreatePayoutNoticeActive(days: 12),
        trial(HostTrialState.active, days: 30, daysLeft: 1): l10n
            .hostCreatePayoutNoticeActive(days: 1),
        trial(
          HostTrialState.scheduled,
          days: 30,
          daysLeft: 30,
          startsAt: starts,
        ): l10n.hostCreatePayoutNoticeScheduled(
          days: 30,
          date: 'Nov 3, 2026',
        ),
        // Nothing about free days once it has ended, with no trial, with
        // terms that are not set, or when the trial is not known.
        trial(HostTrialState.ended, days: 30): l10n.hostCreatePayoutNotice,
        trial(HostTrialState.none, days: 0): l10n.hostCreatePayoutNotice,
        trial(HostTrialState.unconfigured): l10n.hostCreatePayoutNotice,
        null: l10n.hostCreatePayoutNotice,
      };
      for (final MapEntry(key: status, value: text) in cases.entries) {
        await _pump(
          tester,
          body(_state(draft: _trivia).copyWith(trial: status)),
        );
        expect(find.text(text), findsOneWidget, reason: '${status?.state}');
      }
      expect(
        l10n.hostCreatePayoutNoticeNotStarted(days: 90),
        contains('Your first 90 days are free'),
      );
      expect(
        l10n.hostCreatePayoutNoticeActive(days: 12),
        contains('You have 12 days left free'),
      );
      expect(l10n.hostCreatePayoutNotice, isNot(contains('free')));
    });

    testWidgets('a free event has no cancellation policy to choose', (
      tester,
    ) async {
      await _pump(tester, body(_state(draft: _trivia.copyWith(price: '0'))));
      expect(
        find.text(l10n.hostsEditHostedEventScreenLabelCancellationPolicy),
        findsNothing,
      );
    });

    testWidgets('invite only asks for the code and names a bad one', (
      tester,
    ) async {
      final calls = <Object>[];
      await _pump(
        tester,
        body(
          _state(
            draft: _trivia.copyWith(
              admissionPreset: EventAdmissionPreset.inviteOnly.name,
              inviteCode: 'AB',
            ),
            problems: {CreateProblem.inviteCode},
          ),
          calls: calls,
        ),
      );
      final field = find.byKey(const ValueKey<String>('create-invite-code'));
      expect(field, findsOneWidget);
      expect(find.text(inviteCodeValidator('AB', l10n)!), findsOneWidget);
      await tester.enterText(
        find.descendant(of: field, matching: find.byType(EditableText)),
        'LANTERN',
      );
      expect(calls, ['invite:LANTERN']);
    });

    testWidgets('cohort caps and demand pricing open their fields', (
      tester,
    ) async {
      await _pump(
        tester,
        body(
          _state(
            draft: _trivia.copyWith(
              admissionPreset: editFixedCohortCapsPreset,
              maxMen: '12',
            ),
          ),
        ),
      );
      await _openTerms(tester);
      expect(find.byKey(CreateEventFormKeys.maxMen), findsOneWidget);
      expect(find.byKey(CreateEventFormKeys.maxWomen), findsOneWidget);

      await _pump(
        tester,
        body(
          _state(
            draft: _trivia.copyWith(
              admissionPreset: EventAdmissionPreset.balancedSingles.name,
              dynamicPricingEnabled: true,
              dynamicPricingStep: '250',
              dynamicPricingMax: '1500',
            ),
          ),
        ),
      );
      expect(
        find.byKey(CreateEventFormKeys.dynamicPricingStep),
        findsOneWidget,
      );
      expect(find.byKey(CreateEventFormKeys.dynamicPricingMax), findsOneWidget);
    });

    group('early-bird pricing', () {
      final on = _trivia.copyWith(
        price: '500',
        fillPricingEnabled: true,
        fillPricingStep: '50',
        fillPricingPlaces: '10',
        fillPricingMax: '150',
      );

      testWidgets('is offered on a paid event and off to begin with', (
        tester,
      ) async {
        final calls = <Object>[];
        await _pump(tester, body(_state(draft: _trivia), calls: calls));
        expect(find.text('Early-bird pricing'), findsOneWidget);
        expect(find.byKey(CreateEventFormKeys.earlyBirdStep), findsNothing);
        await tester.tap(find.byKey(CreateEventFormKeys.earlyBirdToggle));
        expect(calls, ['earlyBird:true']);

        await _pump(tester, body(_state(draft: on.copyWith(price: '0'))));
        expect(find.text('Early-bird pricing'), findsNothing);
      });

      testWidgets("works out one example from the host's own numbers", (
        tester,
      ) async {
        final calls = <Object>[];
        await _pump(tester, body(_state(draft: on), calls: calls));
        expect(
          find.text(
            'Starts at ₹500. After 10 places it is ₹550. '
            'The last place is ₹600.',
          ),
          findsOneWidget,
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(CreateEventFormKeys.earlyBirdMax),
            matching: find.byType(EditableText),
          ),
          '100',
        );
        expect(calls, ['max:100']);

        await _pump(
          tester,
          body(_state(draft: on)),
          size: const Size(320, 4000),
          textScale: 1.3,
        );
        expect(tester.takeException(), isNull);

        await _pump(tester, body(_state(draft: on.copyWith(capacity: '10'))));
        expect(
          find.text(
            'With 10 places in all, the price never goes up. '
            'Choose fewer places each time.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('demand pricing keeps it off and says why', (tester) async {
        await _pump(
          tester,
          body(
            _state(
              draft: _trivia.copyWith(
                admissionPreset: EventAdmissionPreset.balancedSingles.name,
                dynamicPricingEnabled: true,
                dynamicPricingStep: '250',
                dynamicPricingMax: '1500',
              ),
            ),
          ),
        );
        expect(find.text(l10n.hostEarlyBirdBlocked), findsOneWidget);
        expect(
          tester
              .widget<CatchToggleInput>(
                find.byKey(CreateEventFormKeys.earlyBirdToggle),
              )
              .onChanged,
          isNull,
        );

        // The other way round, demand pricing waits for early-bird pricing.
        await _pump(
          tester,
          body(
            _state(
              draft: on.copyWith(
                admissionPreset: EventAdmissionPreset.balancedSingles.name,
              ),
            ),
          ),
        );
        await _openTerms(tester);
        expect(find.text(l10n.hostEarlyBirdBlocksDemand), findsOneWidget);
      });

      testWidgets('a most under one step says what to set', (tester) async {
        await _pump(
          tester,
          body(
            _state(
              draft: on.copyWith(fillPricingMax: '20'),
              problems: {CreateProblem.earlyBird},
            ),
          ),
        );
        expect(find.text('Set ₹50 or more'), findsOneWidget);
      });
    });

    testWidgets('the waitlist and approval switches report their change', (
      tester,
    ) async {
      final waitlist = <bool>[];
      final approve = <bool>[];
      await _pump(
        tester,
        CreateTicketsBody(
          state: _state(draft: _trivia),
          onSellElsewhere: (_) {},
          onPrice: (_) {},
          onPlaces: (_) {},
          policy: _policy(),
          onWaitlist: waitlist.add,
          onApproveEach: approve.add,
        ),
      );
      await _openTerms(tester);
      expect(find.text("Waitlist when it's full"), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('create-waitlist')));
      await tester.tap(
        find.byKey(const ValueKey<String>('create-approve-each')),
      );
      expect(waitlist, [false]);
      expect(approve, [true]);
    });

    testWidgets('request to join always asks, so its switch gives way', (
      tester,
    ) async {
      await _pump(
        tester,
        body(
          _state(
            draft: _trivia.copyWith(
              admissionPreset: EventAdmissionPreset.requestToJoin.name,
            ),
          ),
        ),
      );
      await _openTerms(tester);
      expect(
        find.byKey(const ValueKey<String>('create-approve-each')),
        findsNothing,
      );
      expect(
        find.text(l10n.hostsEditHostedEventScreenTextRequestsAppearInHost),
        findsOneWidget,
      );
    });

    testWidgets('selling elsewhere keeps price, places and terms off', (
      tester,
    ) async {
      await _pump(
        tester,
        body(_state(draft: _trivia.copyWith(externalBookingMode: true))),
      );
      expect(find.text(l10n.hostCreatePricePerPlace), findsNothing);
      expect(find.text(l10n.hostCreatePayoutNotice), findsNothing);
      expect(
        find.text(l10n.hostsEditHostedEventScreenLabelAdmissionFormat),
        findsNothing,
      );
    });

    testWidgets('selling elsewhere still asks anyone or invite only', (
      tester,
    ) async {
      final calls = <Object>[];
      await _pump(
        tester,
        body(
          _state(draft: _trivia.copyWith(externalBookingMode: true)),
          calls: calls,
        ),
      );
      expect(find.text(l10n.hostCreateWhoCanCome), findsOneWidget);
      for (final admission in ['open', 'invite']) {
        expect(
          find.text(l10n.hostCreateAdmissionTitle(admission: admission)),
          findsOneWidget,
        );
      }
      await tester.tap(find.byKey(const ValueKey('create-admission-invite')));
      expect(calls, [EventAdmissionPreset.inviteOnly]);
    });

    testWidgets('the cohort caps text stacks over its switch at phone width '
        'and double text', (tester) async {
      await _pump(
        tester,
        // The section alone: this checks its own layout.
        EditEventPolicySection(
          state: _state(draft: _trivia),
          handlers: _policy(),
        ),
        size: const Size(375, 4000),
        textScale: 2,
      );
      final note = tester.getRect(
        find.text(l10n.hostsEditHostedEventScreenBodyOptionallyCapStraightMen),
      );
      final title = tester.getRect(
        find.text(l10n.hostsEditHostedEventScreenTitleCohortCaps),
      );
      final toggle = tester.getRect(
        find.byKey(CreateEventFormKeys.cohortCapsToggle),
      );
      expect(title.bottom, lessThanOrEqualTo(note.top));
      expect(toggle.top, greaterThanOrEqualTo(note.bottom));
      expect(toggle.left, closeTo(title.left, 0.5));
      expect(note.right, lessThanOrEqualTo(375));
      expect(tester.takeException(), isNull);
    });
  });

  group('the plan', () {
    testWidgets('lists the steps with their clock times', (tester) async {
      final edits = <EventItineraryItem>[];
      final plan = createPlanTemplate(l10n, CreateFormat.quiz, 150);
      await _pump(
        tester,
        CreatePlanBody(
          state: _state(draft: _trivia.copyWith(itinerary: plan)),
          onTemplate: () {},
          onBlank: () {},
          onEdit: edits.add,
          onAdd: () {},
        ),
      );
      expect(find.text(l10n.hostCreateDoorsAndHellos), findsOneWidget);
      expect(find.text('7:30'), findsOneWidget);
      expect(find.text('8:00'), findsOneWidget);
      expect(find.text(l10n.hostCreateAddStep), findsOneWidget);
      await tester.tap(find.text(l10n.hostCreateGoodbyes));
      expect(edits.single.id, 'goodbyes');
    });
  });

  group('share', () {
    testWidgets('shows the badge, the poster and the link', (tester) async {
      var copied = 0;
      await _pump(
        tester,
        CreateShareBody(
          state: _state(draft: _trivia, eventId: 'event-1', published: true),
          link: '${Brand.webOrigin}/e/event-1',
          onCopyLink: () => copied++,
          onPrint: () {},
          onShareStory: () {},
          onShareWhatsApp: () {},
        ),
      );
      expect(find.text(l10n.hostCreatePublished), findsOneWidget);
      expect(find.text('Tuesday Trivia Night'), findsOneWidget);
      expect(find.text('${Brand.webOrigin}/e/event-1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('create-copy-link')));
      expect(copied, 1);
    });
  });

  group('the desktop panes', () {
    testWidgets('the rail selects the step and the preview names what is '
        'still to set', (tester) async {
      final steps = <CreateStep>[];
      await _pump(
        tester,
        Column(
          children: [
            CreateStepRail(
              state: _state(step: CreateStep.when),
              onStep: steps.add,
            ),
            CreateEditorPreview(
              state: _state(),
              stillToSet: const ['When and where', 'Tickets'],
            ),
          ],
        ),
        size: const Size(1440, 2000),
      );
      expect(find.text(l10n.hostCreateDateToCome), findsOneWidget);
      expect(find.text('When and where · Tickets'), findsOneWidget);
      await tester.tap(
        find.text(l10n.hostCreateRailTitle(step: CreateStep.tickets.name)),
      );
      expect(steps, [CreateStep.tickets]);
    });
  });
}
