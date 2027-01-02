import 'dart:async';

import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/events/rehearsal_practice_controller.dart';
import 'package:catch_host_app/events/rehearsal_practice_scores_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/live/live_scores_body.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_entry_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_runtime_operation_controller.dart';
import 'package:catch_host_app/live/rehearsal/host_event_rehearsal_start_screen.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_guest_link_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_setup_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_simulator_body.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_configuration.dart';
import 'package:catch_live/domain/event_rehearsal_operations.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('start screen makes the practice boundary and choices explicit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const HostEventRehearsalStartScreen(organizerId: 'club-1'),
        overrides: [
          eventRehearsalEntryProvider('club-1', null).overrideWith(
            (ref) async => EventRehearsalEntryData(
              organizerDefaults: const OrganizerHostDefaults(),
              events: const [],
              initialConfiguration: EventRehearsalConfiguration.defaults(
                organizerDefaults: const OrganizerHostDefaults(),
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pump();

    await pumpFeatureUi(tester);
    expect(find.text('Practice run'), findsWidgets);
    final topBar = tester.widget<CatchTopBar>(find.byType(CatchTopBar));
    expect(topBar.title, 'Practice run');
    expect(topBar.variant, CatchTopBarVariant.tool);
    expect(find.byType(CatchPageBody), findsOneWidget);
    expect(
      find.text('Your real event and guests don’t change.'),
      findsOneWidget,
    );
    expect(find.text('Everything goes well'), findsOneWidget);
    // Start rehearsal stays in the dock, in reach without scrolling.
    expect(
      find.descendant(
        of: find.byType(CatchDock),
        matching: find.text('Start practice run'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('practice opens the rebuilt console on the rehearsal', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 932);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _app(
        const HostRehearsalPracticeScreen(
          organizerId: 'club-1',
          sessionId: 'session-1',
        ),
        overrides: [
          eventRehearsalProvider(
            'session-1',
          ).overrideWith((ref) => Stream.value(_bootstrap())),
        ],
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));

    final topBar = tester.widget<CatchTopBar>(find.byType(CatchTopBar));
    expect(topBar.title, 'Courtyard practice');
    expect(topBar.status, 'Practice run');
    // The tag is the rehearsal's virtual clock, not the phone's.
    expect(topBar.live, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice tools carry the guest phone and movement setup', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 4000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _app(
        const HostRehearsalPracticeToolsScreen(
          organizerId: 'club-1',
          sessionId: 'session-1',
        ),
        overrides: [
          eventRehearsalProvider(
            'session-1',
          ).overrideWith((ref) => Stream.value(_bootstrap())),
        ],
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));

    expect(find.text('Practice tools'), findsOneWidget);
    expect(find.byType(EventRehearsalRunSection), findsOneWidget);
    expect(find.byType(EventRehearsalSimulatorBody), findsOneWidget);
    expect(find.byType(EventRehearsalSetupSection), findsOneWidget);
    expect(find.byType(EventRehearsalRosterSection), findsOneWidget);
    expect(find.byType(EventRehearsalRecapSection), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('score rehearsal reuses the rebuilt scores view', (tester) async {
    final state = hostRehearsalPracticeState(_scoreBootstrap());
    expect(state.live.scores, isTrue);
    expect(state.scores.status, HostLiveScoresStatus.ready);
    await _pumpScores(tester, const RehearsalRuntimeOperationState());
    expect(find.byType(HostLiveScoresBody), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stopping a practice countdown shows on Stop, not on Reveal', (
    tester,
  ) async {
    await _pumpScores(
      tester,
      const RehearsalRuntimeOperationState(
        phase: RehearsalRuntimeOperationPhase.submitting,
        kind: RehearsalRuntimeOperationKind.reveal,
        decision: RehearsalRevealAction.cancelPending,
      ),
    );
    final scores = tester.widget<HostLiveScoresBody>(
      find.byType(HostLiveScoresBody),
    );
    expect(scores.stopping, isTrue);
    expect(scores.revealing, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reveal first finishes a Stop that failed', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final rehearsal = _scoreBootstrap(scored: true);
    final runtime = _UnconfirmedStop(rehearsal);
    await tester.pumpWidget(
      _app(
        const CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchScreen(
            body: HostRehearsalPracticeScoresSection(
              organizerId: 'club-1',
              sessionId: 'session-1',
            ),
          ),
        ),
        overrides: [
          eventRehearsalProvider(
            'session-1',
          ).overrideWith((ref) => Stream.value(rehearsal)),
          eventRehearsalRuntimeOperationControllerProvider(
            'session-1',
          ).overrideWith(() => runtime),
        ],
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));

    HostLiveScoresBody scores() =>
        tester.widget<HostLiveScoresBody>(find.byType(HostLiveScoresBody));
    // The countdown is over, so there is no Stop to say it over.
    expect(scores().onStopCountdown, isNull);
    expect(scores().revealError, isA<NetworkException>());

    scores().onReveal();
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate((widget) => widget is CatchDialog),
        matching: find.text('Reveal to everyone'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(runtime.sent, ['stop', 'reveal']);
    expect(scores().revealError, isNull);
  });

  for (final counting in [true, false]) {
    testWidgets(
      'a Stop that failed stays said ${counting ? 'while it counts' : 'once '
                'the countdown ran out'}',
      (tester) async {
        await _pumpScores(
          tester,
          RehearsalRuntimeOperationState(
            kind: RehearsalRuntimeOperationKind.reveal,
            decision: RehearsalRevealAction.cancelPending,
            error: StateError('offline'),
          ),
          counting: counting,
        );
        final stop = find.byKey(const ValueKey('host-live-scores-stop'));
        final failure = find.byType(CatchLocalizedErrorBanner);
        expect(stop, counting ? findsOneWidget : findsNothing);
        expect(failure, findsOneWidget);
        await pumpFeatureUiFor(tester, const Duration(seconds: 10));
        expect(failure, findsOneWidget);
      },
    );
  }

  testWidgets('virtual run controls expose legal actions for a running room', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: EventRehearsalRunSection(
            session: _bootstrap().session,
            isLoading: false,
            onControl: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Move through the event'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Next moment'), findsOneWidget);
    expect(find.text('+15 min'), findsOneWidget);
  });

  testWidgets('practice console reflows at 2x text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 932);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final rehearsal = _bootstrap(title: 'Sunday Morning Singles Mixer');

    await tester.pumpWidget(
      _app(
        const HostRehearsalPracticeScreen(
          organizerId: 'club-1',
          sessionId: 'session-1',
        ),
        textScale: 2,
        overrides: [
          eventRehearsalProvider(
            'session-1',
          ).overrideWith((ref) => Stream.value(rehearsal)),
        ],
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));

    expect(
      tester.widget<CatchTopBar>(find.byType(CatchTopBar)).title,
      'Sunday Morning Singles Mixer',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('issue injection follows the virtual event lifecycle', (
    tester,
  ) async {
    var appliedCount = 0;
    Widget simulator(EventRehearsalStatus status) => Scaffold(
      body: SingleChildScrollView(
        child: EventRehearsalSimulatorBody(
          rehearsal: _bootstrap(status: status),
          isLoading: false,
          onBehavior: (_, _) => appliedCount += 1,
          onFault: (_) {},
        ),
      ),
    );

    await tester.pumpWidget(_app(simulator(EventRehearsalStatus.draft)));
    await tester.pump();

    expect(find.textContaining('Start the practice run'), findsOneWidget);
    expect(find.text('Try it'), findsNothing);

    await tester.pumpWidget(_app(simulator(EventRehearsalStatus.running)));
    await tester.pump();
    await tester.tap(find.text('Try it'));
    expect(appliedCount, 1);
  });

  testWidgets('a setup that does not save stays open with what was changed', (
    tester,
  ) async {
    final saved = <EventRehearsalSetup>[];
    var works = false;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: EventRehearsalSetupSection(
            session: _bootstrap(status: EventRehearsalStatus.ready).session,
            onSave: (_, setup, _, _) async {
              saved.add(setup);
              return works;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('practice.setup')));
    await pumpFeatureUi(tester);
    final title = find.descendant(
      of: find.byKey(const ValueKey('practice.details.title')),
      matching: find.byType(TextField),
    );
    final save = find.byKey(const ValueKey('practice.setup.save'));
    await tester.ensureVisible(title);
    await tester.enterText(title, '');
    await tester.tap(save);
    await pumpFeatureUi(tester);
    expect(saved, isEmpty);

    await tester.enterText(title, 'Rooftop practice');
    await tester.tap(save);
    await pumpFeatureUi(tester);
    expect(saved.single.title, 'Rooftop practice');
    expect(save, findsOneWidget);

    works = true;
    await tester.tap(save);
    await pumpFeatureUi(tester);
    expect(saved, hasLength(2));
    expect(save, findsNothing);
  });
}

Widget _app(Widget child, {List overrides = const [], double textScale = 1}) =>
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: child,
      ),
    );

EventRehearsalBootstrap _bootstrap({
  EventRehearsalStatus status = EventRehearsalStatus.running,
  String title = 'Courtyard practice',
}) => EventRehearsalBootstrap(
  session: EventRehearsalSession(
    id: 'session-1',
    organizerId: 'club-1',
    sourceEventId: null,
    scenario: EventRehearsalScenario.lateAndNoShow,
    seed: 42,
    actorCount: 12,
    actionCount: 2,
    status: status,
    setup: EventRehearsalSetup(
      title: title,
      locationName: 'Practice studio',
      durationMinutes: 120,
      hostGoal: 'Learn the live flow',
      attendeePrompt: 'Say hello to someone new',
      modules: [EventRehearsalModule.arrival, EventRehearsalModule.firstHello],
      movementSimulation: const EventRehearsalMovementSimulation(
        itinerary: [
          EventItineraryItem(
            id: 'stop-1',
            kind: EventItineraryKind.stop,
            offsetMinutes: 30,
            durationMinutes: 20,
            title: 'Courtyard stop',
          ),
        ],
        routePlan: RouteEventPlan(
          version: 2,
          movementMode: RouteMovementMode.walk,
          routeShape: RouteShape.pointToPoint,
          groupStrategy: RouteGroupStrategy.together,
          stopCadence: RouteStopCadence.hostedStops,
          stopKinds: [RouteStopKind.venue],
          roleKinds: [RouteRoleKind.routeLead],
          path: [
            RoutePoint(latitude: 12.9716, longitude: 77.5946),
            RoutePoint(latitude: 12.975, longitude: 77.6),
          ],
          liveTrackingPolicy: RouteLiveTrackingPolicy(
            mode: RouteLiveTrackingMode.hostOnly,
            staleAfterSeconds: 120,
            retentionMinutes: 60,
          ),
        ),
        livePositions: [
          EventRehearsalLivePosition(
            role: 'host',
            latitude: 12.972,
            longitude: 77.595,
            recordedOffsetMinutes: 15,
          ),
        ],
        lateArrivalGuidance: 'Meet the group at Courtyard stop.',
      ),
    ),
    setupRevision: 1,
    runtimeRevision: 2,
    activeStepIndex: 1,
    virtualNow: DateTime.utc(2026, 8, 19, 18),
    fault: EventRehearsalFault.none,
    expiresAt: DateTime.utc(2026, 8, 20, 18),
  ),
  actors: const [
    EventRehearsalActor(
      actorId: 'actor-01',
      displayName: 'Rhea',
      persona: 'firstTimer',
      status: EventRehearsalActorStatus.present,
      guestMoment: EventRehearsalGuestMoment.firstHello,
      optedOut: false,
      keepApartActorIds: [],
      helpRequested: false,
      promptCompleted: false,
    ),
  ],
  actions: [
    EventRehearsalActionRecord(
      clientActionId: 'action-1',
      actorId: 'actor-01',
      kind: 'behavior',
      name: 'arrive',
      runtimeRevision: 2,
      virtualNow: DateTime.utc(2026, 8, 19, 18),
    ),
  ],
  guestUrl: '${Brand.webOrigin}/rehearse/practice-1',
  canUseInternalFaults: true,
);

/// The Scores view of a practice round where [operation] stands.
Future<void> _pumpScores(
  WidgetTester tester,
  RehearsalRuntimeOperationState operation, {
  bool counting = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(430, 1400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      const CatchRoot(
        theme: CatchThemeMode.night,
        child: CatchScreen(
          body: HostRehearsalPracticeScoresSection(
            organizerId: 'club-1',
            sessionId: 'session-1',
          ),
        ),
      ),
      overrides: [
        eventRehearsalProvider('session-1').overrideWith(
          (ref) => Stream.value(_scoreBootstrap(counting: counting)),
        ),
        eventRehearsalRuntimeOperationControllerProvider(
          'session-1',
        ).overrideWithValue(operation),
      ],
    ),
  );
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
}

EventRehearsalBootstrap _scoreBootstrap({
  bool scored = false,
  bool counting = false,
}) {
  final base = _bootstrap();
  final setup = EventRehearsalSetup.fromMap({
    ...base.session.setup.toJson(),
    'moduleIds': [
      EventRehearsalModule.pods.name,
      EventRehearsalModule.reveal.name,
    ],
    'unitOutcome': RehearsalOutcomeKind.score.name,
  });
  return EventRehearsalBootstrap(
    session: EventRehearsalSession(
      id: base.session.id,
      organizerId: base.session.organizerId,
      sourceEventId: base.session.sourceEventId,
      scenario: base.session.scenario,
      seed: base.session.seed,
      actorCount: base.session.actorCount,
      actionCount: base.session.actionCount,
      status: base.session.status,
      setup: setup,
      setupRevision: base.session.setupRevision,
      runtimeRevision: base.session.runtimeRevision,
      activeStepIndex: base.session.activeStepIndex,
      virtualNow: base.session.virtualNow,
      fault: base.session.fault,
      expiresAt: base.session.expiresAt,
    ),
    actors: const [
      EventRehearsalActor(
        actorId: 'actor-01',
        displayName: 'Maya Shah',
        persona: 'practice',
        status: EventRehearsalActorStatus.present,
        guestMoment: EventRehearsalGuestMoment.assignment,
        optedOut: false,
        keepApartActorIds: [],
        helpRequested: false,
        promptCompleted: true,
        layoutUnitId: 'table-1',
      ),
      EventRehearsalActor(
        actorId: 'actor-02',
        displayName: 'Jordan Lee',
        persona: 'practice',
        status: EventRehearsalActorStatus.present,
        guestMoment: EventRehearsalGuestMoment.assignment,
        optedOut: false,
        keepApartActorIds: [],
        helpRequested: false,
        promptCompleted: true,
        layoutUnitId: 'table-2',
      ),
    ],
    actions: base.actions,
    guestUrl: base.guestUrl,
    canUseInternalFaults: base.canUseInternalFaults,
    outcomeReview: RehearsalOutcomeReview(
      kind: RehearsalOutcomeKind.score,
      revision: scored ? 2 : 0,
      unitIds: const ['table-1', 'table-2'],
      records: [
        if (scored)
          for (final (index, unit) in ['table-1', 'table-2'].indexed)
            RehearsalOutcomeRecord(
              unitId: unit,
              round: 0,
              outcome: RehearsalScoreOutcome(index + 3),
              stateRevision: index + 1,
              recordedAt: base.session.virtualNow,
            ),
      ],
    ),
    revealReview: RehearsalRevealReview(
      revision: 0,
      status: counting
          ? RehearsalRevealStatus.countingDown
          : RehearsalRevealStatus.idle,
      publishedRound: -1,
      pendingRound: counting ? 0 : null,
      startedAt: counting ? base.session.virtualNow : null,
      countdownSeconds: 10,
    ),
  );
}

/// A stop whose answer never came, until it is sent again.
class _UnconfirmedStop extends EventRehearsalRuntimeOperationController {
  _UnconfirmedStop(this.rehearsal);

  final EventRehearsalBootstrap rehearsal;
  final sent = <String>[];

  @override
  RehearsalRuntimeOperationState build(String sessionId) =>
      const RehearsalRuntimeOperationState(
        phase: RehearsalRuntimeOperationPhase.retryRequired,
        kind: RehearsalRuntimeOperationKind.reveal,
        decision: RehearsalRevealAction.cancelPending,
        error: NetworkException('unavailable', 'Offline'),
      );

  @override
  Future<EventRehearsalBootstrap> retry() async {
    sent.add('stop');
    state = const RehearsalRuntimeOperationState(
      phase: RehearsalRuntimeOperationPhase.saved,
    );
    return rehearsal;
  }

  @override
  Future<EventRehearsalBootstrap> changeReveal({
    required EventRehearsalBootstrap snapshot,
    required RehearsalRevealAction decision,
    int? expectedRound,
    int? countdownSeconds,
  }) async {
    sent.add('reveal');
    return rehearsal;
  }
}
