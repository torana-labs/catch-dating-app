import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_visits_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_success_room_setup_section.dart';
import 'package:catch_host_app/live/formats/formats_pods_body.dart';
import 'package:catch_host_app/live/formats/formats_pods_controller.dart';
import 'package:catch_host_app/live/formats/formats_pods_state.dart';
import 'package:catch_host_app/live/formats/formats_sweep_body.dart';
import 'package:catch_host_app/live/formats/formats_sweep_state.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_room_body.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_test_support/event_success/event_assistance_checkpoint_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_departure_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live/formats_fixtures.dart';
import '../support/live/live_fixtures.dart';
import 'matches_fixtures.dart';

/// During a night a part that is still loading or could not be read must never
/// say there is nothing, and must leave every control that works in place.

final _refused = StateError('refused');

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  Size size = const Size(390, 1800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          theme: CatchThemeMode.night,
          // As the screen frames it: wide, the panes scroll on their own.
          child: size.width >= 1024
              ? CatchScreen.fixed(body: body)
              : CatchScreen(body: body),
        ),
      ),
    ),
  );
  await tester.pump();
}

CatchPageBody _page(Widget child) => CatchPageBody.screen(child: child);

void main() {
  testWidgets('tablet scores: waiting and failed are not an empty table', (
    tester,
  ) async {
    var retried = 0;
    HostLiveBody body({bool checking = false, Object? error}) => HostLiveBody(
      state: HostLiveState(
        status: HostLiveStatus.running,
        steps: livePlanSteps(1),
        activeIndex: 1,
        outcome: EventSuccessUnitOutcome.score,
        scoresChecking: checking,
        scoresError: error,
      ),
      now: liveDoors,
      onNext: () {},
      onBack: () {},
      onFinish: () {},
      onOpenNeed: (_) {},
      onAllNeeds: () {},
      onEnterScores: () {},
      onMessage: () {},
      onRetry: () => retried++,
      onChooseFormat: () {},
    );
    const wide = Size(1194, 834);

    await _pump(tester, body(checking: true), size: wide);
    expect(find.text('Teams show up once guests are placed'), findsNothing);

    await _pump(tester, body(error: _refused), size: wide);
    expect(find.text('Teams show up once guests are placed'), findsNothing);
    expect(find.text('We couldn’t load scores'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
    // The night still moves on.
    expect(find.text('Back a step'), findsOneWidget);

    await _pump(tester, body(), size: wide);
    expect(find.text('Teams show up once guests are placed'), findsOneWidget);
  });

  testWidgets('room: waiting and failed are not an empty room', (tester) async {
    var retried = 0;
    HostLiveRoomBody body({bool checking = false, Object? error}) =>
        HostLiveRoomBody(
          state: HostLiveState(
            status: HostLiveStatus.running,
            teamsChecking: checking,
            teamsError: error,
          ),
          onRetry: () => retried++,
        );

    await _pump(tester, body(checking: true));
    expect(find.text('Nobody is placed yet'), findsNothing);

    await _pump(tester, body(error: _refused));
    expect(find.text('Nobody is placed yet'), findsNothing);
    expect(find.text('We couldn’t load the seat map'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    await _pump(tester, body());
    expect(find.text('Nobody is placed yet'), findsOneWidget);
  });

  test(
    'results without a plan have no teams instead of loading for good',
    () async {
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          watchEventSuccessPlanProvider(
            liveEvent.id,
          ).overrideWith((ref) => Stream.value(null)),
          watchEventSuccessStandingsProvider(
            liveEvent.id,
          ).overrideWith((ref) => Stream.value(null)),
          watchEventSuccessAssignmentsProvider(
            liveEvent.id,
          ).overrideWith((ref) => Stream.value(const [])),
          watchEventAttendeesProvider(
            liveEvent.id,
          ).overrideWith((ref) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);
      final provider = hostLiveScoresControllerProvider(liveEvent);
      container.listen(provider, (_, _) {});
      for (var i = 0; i < 10; i++) {
        await container.pump();
        await flushTestEventQueue(times: 1);
      }
      final state = container.read(provider);
      expect(state.status, HostLiveScoresStatus.ready);
      expect(state.units, isEmpty);
    },
  );

  test('pods: runners still loading or failed are not "no pods"', () {
    final event = liveEvent;
    final runner = formatsAttendees(event, names: const ['Tara Menon']).single;
    HostFormatsPodsState pods(AsyncValue<Never> read) => hostFormatsPodsState(
      event: event,
      runners: <EventAttendee>[runner],
      memberships: {runner.id: read},
    );

    expect(
      pods(const AsyncValue.loading()).status,
      HostFormatsPodsStatus.loading,
    );
    final failed = pods(AsyncValue.error(_refused, StackTrace.empty));
    expect(failed.status, HostFormatsPodsStatus.error);
    expect(failed.error, same(_refused));
    expect(
      hostFormatsPodsState(
        event: event,
        runners: const [],
        memberships: const {},
      ).status,
      HostFormatsPodsStatus.noPods,
    );
  });

  testWidgets('one pod: waiting and failed are not "No runners yet"', (
    tester,
  ) async {
    var retried = 0;
    HostFormatsPodsBody body({bool checking = false, Object? error}) =>
        HostFormatsPodsBody(
          state: HostFormatsPodsState(
            status: HostFormatsPodsStatus.ready,
            pods: const [
              HostFormatsPod(id: 'chatty', label: 'Chatty', runners: []),
            ],
            checking: checking,
            podsError: error,
          ),
          onPlace: (_, _) {},
          onRules: () {},
          onRetry: () => retried++,
          onAddPods: () {},
        );

    await _pump(tester, body(checking: true));
    expect(find.text('Chatty'), findsOneWidget);
    expect(find.text('No runners yet'), findsNothing);
    expect(find.text('Every runner has a pod'), findsNothing);

    await _pump(tester, body(error: _refused));
    expect(find.text('No runners yet'), findsNothing);
    expect(find.text('Every runner has a pod'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    await _pump(tester, body());
    expect(find.text('No runners yet'), findsOneWidget);
    expect(find.text('Every runner has a pod'), findsOneWidget);
  });

  testWidgets('sweep: nobody checked in is not everyone back', (tester) async {
    await _pump(
      tester,
      HostFormatsSweepBody(
        state: const HostFormatsSweepState(
          status: HostFormatsSweepStatus.ready,
        ),
        onAccounted: (_) {},
        onCall: (_) {},
        onRetry: () {},
      ),
    );
    expect(find.text('Everyone is back'), findsNothing);
    expect(find.text('Nobody has checked in yet'), findsOneWidget);
  });

  testWidgets('sweep: what comes next says when it could not be read', (
    tester,
  ) async {
    var retried = 0;
    await _pump(
      tester,
      HostFormatsSweepBody(
        state: HostFormatsSweepState(
          status: HostFormatsSweepStatus.ready,
          checkedIn: 8,
          closeOutError: _refused,
        ),
        onAccounted: (_) {},
        onCall: (_) {},
        onRetry: () => retried++,
      ),
    );
    expect(find.text('Everyone is back'), findsWidgets);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('group roster: waiting and failed are not an empty group', (
    tester,
  ) async {
    var retried = 0;
    EventAssistanceGroupRosterSection roster({
      bool loading = false,
      Object? error,
      List<EventAssistanceGroupGuest> guests = const [],
    }) => EventAssistanceGroupRosterSection(
      guests: guests,
      onReview: (_) {},
      loading: loading,
      error: error,
      onReload: () => retried++,
    );

    await _pump(tester, _page(roster(loading: true)));
    expect(find.text('No guests in this group'), findsNothing);

    await _pump(tester, _page(roster(error: _refused)));
    expect(find.text('No guests in this group'), findsNothing);
    expect(find.text('We couldn’t load the roster'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    // Guests it already knows can still be reviewed.
    await _pump(
      tester,
      _page(
        roster(error: _refused, guests: const [(id: 'a', name: 'Tara Menon')]),
      ),
    );
    expect(find.text('We couldn’t load the roster'), findsOneWidget);
    expect(find.byType(CatchButton), findsWidgets);

    await _pump(tester, _page(roster()));
    expect(find.text('No guests in this group'), findsOneWidget);
  });

  testWidgets('departure roster: a failed list can be read again', (
    tester,
  ) async {
    var retried = 0;
    await _pump(
      tester,
      _page(
        EventAssistanceDepartureSection(
          reviewIdentity: Object(),
          destinations: const [
            (target: departureStop, label: 'Next stop', detail: ''),
          ],
          guests: const [],
          canConfirm: true,
          actorUid: 'host-1',
          serverTime: departureNow,
          checkpointUntil: departureNow + 7200000,
          phase: EventAssistanceDeparturePhase.ready,
          rosterError: _refused,
          onRetryRoster: () => retried++,
          onConfirm: (_) {},
          onRetry: () {},
          onReload: () {},
          onDone: () {},
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await pumpFeatureUi(tester);
    }

    await tap(find.text('Where are you heading?'));
    await tap(find.text('Next stop'));
    await tap(find.byKey(const ValueKey('departure.recordRoster')));
    expect(find.text('We couldn’t load the roster'), findsOneWidget);
    await tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('a roster search with no match can be cleared', (tester) async {
    final ids = [for (var i = 0; i < 13; i++) 'guest-${i + 10}'];
    final names = {for (final id in ids) id: 'Tara $id'};
    final members =
        (checkpointResult(checkpointWire(ids: ids)).view.availability
                as AssistanceCheckpointRoster)
            .members;
    for (final roster in <Widget>[
      EventAssistanceCheckpointVisitsSection(
        members: members,
        names: names,
        reviewableGuestIds: const {},
        onReview: null,
      ),
      EventAssistanceCheckpointRosterSection(
        members: members,
        names: names,
        selectedIds: const {},
        onChanged: (_) {},
      ),
      EventAssistanceDepartureRosterSection(
        guests: [for (final id in ids) (id: id, name: names[id]!)],
        selectedIds: const {},
        onChanged: (_) {},
      ),
    ]) {
      await _pump(tester, _page(roster));
      expect(find.text('Tara guest-10'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'zzz');
      await pumpFeatureUi(tester);
      expect(find.text('No guests match'), findsOneWidget);

      await tester.tap(find.text('Clear search'));
      await pumpFeatureUi(tester);
      expect(find.text('No guests match'), findsNothing);
      expect(find.text('Tara guest-10'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('help: Open and Handled stay while loading and after failure', (
    tester,
  ) async {
    for (final (loading, error) in [(true, null), (false, _refused)]) {
      final chosen = <AssistanceCaseStatus>[];
      var reloaded = 0;
      await _pump(
        tester,
        _page(
          EventAssistanceHelpQueueSection(
            items: const [],
            loading: loading,
            error: error,
            status: AssistanceCaseStatus.open,
            onStatus: chosen.add,
            onReview: (_) {},
            onReload: () => reloaded++,
          ),
        ),
      );
      expect(find.text('Nobody is asking for help'), findsNothing);
      await tester.tap(find.text('Handled'));
      expect(chosen, [AssistanceCaseStatus.resolved]);
      if (error == null) continue;
      expect(find.text('We couldn’t load help requests'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(reloaded, 1);
    }
  });

  testWidgets('room layouts: a new one can be made whatever happened', (
    tester,
  ) async {
    EventSuccessRoomSetupSection layouts(
      CatchAsyncState<List<EventSuccessLayout>> state,
    ) => EventSuccessRoomSetupSection(
      layoutsState: state,
      selectedLayoutId: null,
      usesWholeGroup: false,
      enabled: true,
      isSavingLayout: false,
      onSelected: (_) {},
      onSaveLayout: (layout) async => layout,
    );
    final create = find.text('Create reusable layout');

    await _pump(tester, _page(layouts(const CatchAsyncState.loading())));
    expect(find.text('No saved layouts yet'), findsNothing);
    expect(create, findsOneWidget);

    await _pump(tester, _page(layouts(CatchAsyncState.error(_refused))));
    expect(find.text('No saved layouts yet'), findsNothing);
    expect(find.text('We couldn’t load room layouts'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(create, findsOneWidget);

    await _pump(tester, _page(layouts(const CatchAsyncState.data([]))));
    expect(find.text('No saved layouts yet'), findsOneWidget);
    expect(create, findsOneWidget);
  });

  testWidgets('matches: what needs the host stays when the board fails', (
    tester,
  ) async {
    for (final status in [HostMatchesStatus.loading, HostMatchesStatus.error]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: contestsOverrides(
            matchesEvent,
            HostMatchesState(status: status, error: _refused),
            live: contestsLiveState(
              needs: [HostLiveHelpNeed(liveHelpRequest())],
            ),
          ),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: contestsScreen(matchesEvent),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Needs you now'), findsOneWidget, reason: status.name);
      expect(
        find.text('We couldn’t load the live board'),
        status == HostMatchesStatus.error ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
