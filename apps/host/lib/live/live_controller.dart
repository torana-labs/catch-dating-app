import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation_roster.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_host_app/live/assistance/event_assistance_cases_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_deliveries_provider.dart';
import 'package:catch_host_app/live/assistance/event_success_outcome_units_state.dart';
import 'package:catch_host_app/live/assistance/event_success_presence_summary_provider.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_assistance_case.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_presence.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_live/parts/live_plan_step_row.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'live_controller.g.dart';

/// Whether tonight runs on this console: a night in one room, seated by a
/// saved layout or not (the Room view carries the seat map). A night that
/// moves (stops on a route, pace groups, live tracking or a sweep at the
/// end) runs on its run or crawl board instead. The plan is not needed to
/// decide; [plan] stays for callers that pass it.
bool hostLiveConsoleFits(Event event) {
  final profile = EventSuccessActivityProfile.forFormat(event.eventFormat);
  final route = event.eventFormat.routePlan;
  return profile.accountability != EventSuccessAccountability.sweep &&
      !event.itinerary.any((stop) => stop.location != null) &&
      !(route?.groupStrategy == RouteGroupStrategy.paceGroups &&
          (route?.paceGroups.isNotEmpty ?? false)) &&
      route?.liveTrackingPolicy.enabled != true;
}

/// The live console, composed from listeners only: the plan, the roster,
/// presence and late arrivals, open help requests, deliveries waiting on the
/// host, the teams and the scoreboard. Nothing polls, and no command
/// invalidates a read; each listener delivers the result.
@riverpod
HostLiveState hostLiveController(Ref ref, Event event) {
  // The plan decides the whole console: it waits, fails or says there is no
  // plan as one screen.
  final planRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  );
  final plan = planRead.value;
  if (plan == null) {
    if (planRead.hasError) {
      return HostLiveState(status: HostLiveStatus.error, error: planRead.error);
    }
    return planRead.hasData
        ? const HostLiveState(status: HostLiveStatus.noPlan)
        : const HostLiveState.loading();
  }
  // Details: the counts fall back to the event's own until the roster
  // answers, and the leader, rounds and team count stay hidden until the
  // scoreboard and the teams do. The scores and the room say whether those
  // two are still on their way or could not be read.
  final roster = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventParticipationRosterProvider(event.id)),
  ).value;
  final profile = EventSuccessActivityProfile.forFormat(event.eventFormat);
  final board = profile.unitOutcome == EventSuccessUnitOutcome.none
      ? null
      : _watchBoard(ref, event.id, profile.unitOutcome);
  final assignmentsRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessAssignmentsProvider(event.id)),
  );
  final seats = _seatsUnits(plan);
  // The needs section: until every source answers, an empty list is not an
  // all-clear, and a source that failed says so with Try again.
  final presence = ref.watch(
    eventSuccessPresenceSummaryProvider(
      organizerId: event.organizerId,
      eventId: event.id,
      eventStartMillis: event.startTime.millisecondsSinceEpoch,
    ),
  );
  final cases = ref.watch(
    eventAssistanceCasesProvider(
      EventAssistanceCaseQuery(
        organizerId: event.organizerId,
        eventId: event.id,
      ),
    ),
  );
  final deliveries = ref.watch(
    eventAssistanceDeliveriesProvider(
      EventAssistanceDeliveryQuery(
        organizerId: event.organizerId,
        eventId: event.id,
      ),
    ),
  );
  final presenceRead = catchAsyncStateFromAsyncValue(presence);
  final casesRead = catchAsyncStateFromAsyncValue(cases);
  final deliveriesRead = catchAsyncStateFromAsyncValue(deliveries);
  final needsReads = <CatchAsyncState<Object?>>[
    casesRead,
    deliveriesRead,
    presenceRead,
  ];
  return hostLiveState(
    event: event,
    plan: plan,
    roster: roster,
    standings: board?.value,
    scoresChecking: board?.isLoading ?? false,
    scoresError: board?.error,
    assignments: assignmentsRead.value ?? const <EventSuccessAssignment>[],
    teamsChecking: seats && assignmentsRead.isLoading,
    teamsError: seats ? assignmentsRead.error : null,
    presence: presenceRead.value,
    cases: casesRead.value?.page.cases ?? const <AssistanceHostCase>[],
    deliveries:
        deliveriesRead.value?.page.deliveries ??
        const <AssistanceHostDelivery>[],
    needsChecking: needsReads.any((read) => read.isLoading),
    needsError: needsReads.where((read) => read.hasError).firstOrNull?.error,
  );
}

/// The saved results of an event. A night that records who finished has no
/// standings on the server, so its board is read from the saved rounds.
CatchAsyncState<EventSuccessStandings?> _watchBoard(
  Ref ref,
  String eventId,
  EventSuccessUnitOutcome outcome,
) => catchAsyncStateFromAsyncValue(
  outcome == EventSuccessUnitOutcome.completion
      ? ref.watch(watchEventSuccessCompletionProvider(eventId))
      : ref.watch(watchEventSuccessStandingsProvider(eventId)),
);

/// The live console from plain values: the plan and the event's own
/// counts, the roster, the scoreboard (for a format that keeps score), the
/// teams, presence and its late arrivals, help requests and deliveries.
/// [needsChecking] says a needs source has not answered yet, and
/// [needsError] is the failure of one that could not be read; the
/// scoreboard and the teams say the same of theirs. Without
/// [boards] the console offers neither the room nor the format's board,
/// which read and move a real event's guests. The live listeners and the
/// rehearsal's practice console both build it here.
HostLiveState hostLiveState({
  required Event event,
  required EventSuccessPlan plan,
  EventParticipationRoster? roster,
  EventSuccessStandings? standings,
  bool scoresChecking = false,
  Object? scoresError,
  List<EventSuccessAssignment> assignments = const [],
  bool teamsChecking = false,
  Object? teamsError,
  EventSuccessPresenceSummary? presence,
  List<AssistanceHostCase> cases = const [],
  List<AssistanceHostDelivery> deliveries = const [],
  bool needsChecking = false,
  Object? needsError,
  bool boards = true,
}) {
  final format = catchFormatForActivity(event.activityKind);
  final runtime = EventSuccessRuntime(
    plan: plan,
    event: event,
    now: event.startTime,
  );
  final runOfShow = runtime.runOfShowSteps;
  final activeIndex = runOfShow.isEmpty
      ? 0
      : plan.activeStepIndex.clamp(0, runOfShow.length - 1);
  final finished = plan.status == EventSuccessPlanStatus.complete;
  final steps = <HostLivePlanStep>[];
  var startsAt = event.startTime;
  for (final (index, step) in runOfShow.indexed) {
    steps.add(
      HostLivePlanStep(
        step: step,
        startsAt: startsAt,
        status: finished || index < activeIndex
            ? LivePlanStepStatus.done
            : index == activeIndex
            ? LivePlanStepStatus.now
            : LivePlanStepStatus.next,
      ),
    );
    startsAt = startsAt.add(Duration(minutes: step.durationMinutes));
  }

  final profile = EventSuccessActivityProfile.forFormat(event.eventFormat);
  final scores = profile.unitOutcome != EventSuccessUnitOutcome.none;
  final units = _units(plan, assignments);
  final contests = boards && plan.hostDraft.hasContests;
  final ranked = [...?(scores ? standings : null)?.entries]
    ..sort((a, b) => a.position.compareTo(b.position));

  return HostLiveState(
    status: finished ? HostLiveStatus.finished : HostLiveStatus.running,
    format: format,
    steps: List<HostLivePlanStep>.unmodifiable(steps),
    activeIndex: activeIndex,
    liveControlRevision: plan.liveControlRevision,
    checkedIn: roster == null || roster.checkedInCount == 0
        ? event.attendedCount
        : roster.checkedInCount,
    booked: roster == null || roster.bookedCount == 0
        ? event.signedUpCount
        : roster.bookedCount,
    places: event.capacityLimit,
    // Where partners rotate the scoreboard lists players, not teams.
    teams: ranked.isNotEmpty && !_partnersRotate(event)
        ? ranked.length
        : units.length,
    // Finishing a round is not a race, so nobody leads one.
    leader: profile.unitOutcome == EventSuccessUnitOutcome.completion
        ? null
        : ranked.firstOrNull?.unitLabel,
    needs: List<HostLiveNeed>.unmodifiable([
      // Most urgent first: a guest asking, a guest waiting for a place,
      // then a message that did not arrive; oldest first within each.
      ...(cases.whereType<AssistanceOpenHostCase>().toList()
            ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt)))
          .map(HostLiveHelpNeed.new),
      ...((presence?.lateArrivals ?? const []).toList()..sort(
            (a, b) => a.checkedInAtMillis.compareTo(b.checkedInAtMillis),
          ))
          .map(HostLiveArrivalNeed.new),
      ...(deliveries.whereType<AssistanceActionableDelivery>().toList()
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt)))
          .map(HostLiveDeliveryNeed.new),
    ]),
    needsChecking: needsChecking,
    needsError: needsError,
    standings: List.unmodifiable(ranked),
    scoredRounds: !scores || standings == null
        ? 0
        : standings.latestRoundIndex + 1,
    scoresChecking: scoresChecking,
    scoresError: scoresError,
    outcome: profile.unitOutcome,
    units: boards ? units : const <HostLiveUnit>[],
    teamsChecking: boards && teamsChecking,
    teamsError: boards ? teamsError : null,
    presenceRevision: presence?.liveControlRevision ?? plan.liveControlRevision,
    contests: contests,
    formatView: !boards
        ? null
        : !contests
        ? hostLiveFormatView(event)
        // Who plays together; anyone who plays alone has no board to open.
        : (plan.entry?.kind ?? EventEntryKind.person) == EventEntryKind.person
        ? null
        : HostLiveFormatView.mix,
    stepStartedAt: _millis(plan.stepStartedAtMs),
    pausedAt: finished ? null : _millis(plan.pausedAtMs),
  );
}

/// The formats board a night runs on: court rotations get the court
/// board, team nights get team mixing, a route with stops gets the crawl
/// board, and pace pods get the pods board.
HostLiveFormatView? hostLiveFormatView(Event event) =>
    switch (event.eventFormat.interactionModel) {
      EventInteractionModel.pairedRotations => HostLiveFormatView.courts,
      EventInteractionModel.teamRotations => HostLiveFormatView.mix,
      EventInteractionModel.routeStops => HostLiveFormatView.crawl,
      EventInteractionModel.pacePods => HostLiveFormatView.pods,
      _ => null,
    };

/// The scores screen, composed from the plan, the scoreboard, the teams and
/// the checked-in guests (whose arrival groups are teams too). Where partners
/// rotate, the court rotations say who is on each side.
@riverpod
HostLiveScoresState hostLiveScoresController(Ref ref, Event event) {
  // Every read is the screen: the first failure fails it, and it waits for
  // all of them. The scoreboard alone may answer with nothing before round one.
  final planRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  );
  final outcome = EventSuccessActivityProfile.forFormat(
    event.eventFormat,
  ).unitOutcome;
  final standingsState = _watchBoard(ref, event.id, outcome);
  final assignmentsRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessAssignmentsProvider(event.id)),
  );
  final attendeesRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(event.id)),
  );
  final rotationsRead = _partnersRotate(event)
      ? catchAsyncStateFromAsyncValue(
          ref.watch(watchEventSuccessRotationAssignmentsProvider(event.id)),
        )
      : null;
  for (final read in <CatchAsyncState<Object?>>[
    planRead,
    standingsState,
    assignmentsRead,
    attendeesRead,
    ?rotationsRead,
  ]) {
    if (read.hasError) {
      return HostLiveScoresState(
        status: HostLiveScoresStatus.error,
        error: read.error,
      );
    }
  }
  final plan = planRead.value;
  // Without a plan nobody is placed, so there is nothing to wait for.
  if (plan == null && planRead.hasData) {
    return HostLiveScoresState(
      status: HostLiveScoresStatus.ready,
      outcome: outcome,
    );
  }
  final assignments = assignmentsRead.value;
  final attendees = attendeesRead.value;
  if (plan == null ||
      standingsState.isLoading ||
      assignments == null ||
      attendees == null ||
      (rotationsRead != null && rotationsRead.value == null)) {
    return const HostLiveScoresState.loading();
  }
  return hostLiveScoresState(
    outcome: outcome,
    plan: plan,
    standings: standingsState.value,
    assignments: assignments,
    rotationAssignments: rotationsRead?.value,
    attendees: attendees,
  );
}

/// Whether guests change partners every round, so points add up by player.
bool _partnersRotate(Event event) =>
    EventSuccessActivityProfile.forFormat(event.eventFormat).interactionModel ==
    EventInteractionModel.pairedRotations;

/// The scores screen from plain values: the plan, the scoreboard, the
/// teams and the checked-in guests, or the [rotationAssignments] where
/// partners rotate. The live listeners and the rehearsal's practice console
/// both build it here; a rehearsal has no rotations and scores its groups.
HostLiveScoresState hostLiveScoresState({
  EventSuccessUnitOutcome outcome = EventSuccessUnitOutcome.score,
  required EventSuccessPlan plan,
  required EventSuccessStandings? standings,
  required List<EventSuccessAssignment> assignments,
  required List<EventAttendee> attendees,
  List<EventSuccessAssignment>? rotationAssignments,
}) {
  final latest = standings?.latestRoundIndex ?? -1;
  final round = latest + 1;
  final courtSides = rotationAssignments == null
      ? null
      : round > plan.publishedRotationRoundIndex
      ? const <HostLiveScoreSide>[]
      : eventSuccessHostCourtSides(
          roundIndex: round,
          rotationAssignments: rotationAssignments,
          names: hostFormatsNames(attendees),
        );
  final totals = <String, num>{
    for (final entry
        in standings?.entries ?? const <EventSuccessStandingEntry>[])
      entry.unitId: entry.value,
  };
  final positions = <String, int>{
    for (final entry
        in standings?.entries ?? const <EventSuccessStandingEntry>[])
      entry.unitId: entry.position,
  };
  final units = <String, HostLiveScoreUnit>{
    for (final entry
        in standings?.entries ?? const <EventSuccessStandingEntry>[])
      entry.unitId: HostLiveScoreUnit(
        id: entry.unitId,
        label: entry.unitLabel,
        total: entry.value,
      ),
  };
  final playing = courtSides == null
      ? eventSuccessHostOutcomeUnits(
          assignments: assignments,
          operationalAttendees: attendees,
        )
      : [for (final side in courtSides) ...side.units];
  for (final unit in playing) {
    units.putIfAbsent(
      unit.id,
      () => HostLiveScoreUnit(
        id: unit.id,
        label: unit.label,
        total: totals[unit.id] ?? 0,
      ),
    );
  }
  final ordered = units.values.toList()
    ..sort((a, b) {
      final byPlace = (positions[a.id] ?? 1 << 20).compareTo(
        positions[b.id] ?? 1 << 20,
      );
      return byPlace != 0 ? byPlace : a.label.compareTo(b.label);
    });
  final revealNext = plan.publishedRevealRoundIndex + 1;
  return HostLiveScoresState(
    status: HostLiveScoresStatus.ready,
    outcome: outcome,
    units: List.unmodifiable(ordered),
    courtSides: courtSides,
    roundIndex: round,
    standingsRevision: standings?.revision ?? 0,
    liveControlRevision: plan.liveControlRevision,
    revealRoundIndex: revealNext <= latest ? revealNext : null,
    countingDown: plan.revealStatus == EventSuccessRevealStatus.countingDown,
    countdownSeconds: plan.structureConfig.revealCountdownSeconds,
    standings: List.unmodifiable(
      <EventSuccessStandingEntry>[...?standings?.entries]
        ..sort((a, b) => a.position.compareTo(b.position)),
    ),
  );
}

/// The live console's command on its reads.
@riverpod
HostLiveReadActions hostLiveReadActions(Ref ref) => HostLiveReadActions(ref);

/// Starts the console's reads again after a failure.
class HostLiveReadActions {
  HostLiveReadActions(this._ref);

  final Ref _ref;

  /// Starts again the reads behind the console after some failed. [errors]
  /// are the failures the screen shows; the reads that raised them start
  /// again too, such as a presence source behind the needs section.
  void retry(Event event, {Iterable<Object?> errors = const []}) {
    final failed = {
      for (final error in errors.nonNulls) ...readsThatFailedWith(error),
    };
    failed.forEach(_ref.invalidate);
    _ref.invalidate(watchEventSuccessPlanProvider(event.id));
    final cases = eventAssistanceCasesProvider(
      EventAssistanceCaseQuery(
        organizerId: event.organizerId,
        eventId: event.id,
      ),
    );
    if (_ref.read(cases.exists)) _ref.read(cases.notifier).reload();
    final deliveries = eventAssistanceDeliveriesProvider(
      EventAssistanceDeliveryQuery(
        organizerId: event.organizerId,
        eventId: event.id,
      ),
    );
    if (_ref.read(deliveries.exists)) _ref.read(deliveries.notifier).reload();
  }
}

/// Whether the plan places guests in teams or at tables.
bool _seatsUnits(EventSuccessPlan plan) =>
    switch (plan.structureConfig.unitKind) {
      EventSuccessUnitKind.wholeGroup || EventSuccessUnitKind.pairs => false,
      _ => true,
    };

/// The plan's teams or tables, each with the guests placed in it.
List<HostLiveUnit> _units(
  EventSuccessPlan plan,
  List<EventSuccessAssignment> assignments,
) {
  if (!_seatsUnits(plan)) return const <HostLiveUnit>[];
  final seated = <String, int>{};
  for (final assignment in assignments) {
    final label = assignment.unitLabel ?? assignment.label;
    if (label.trim().isEmpty) continue;
    seated[label] = (seated[label] ?? 0) + 1;
  }
  final labels = seated.keys.toList()..sort();
  return List<HostLiveUnit>.unmodifiable([
    for (final label in labels)
      HostLiveUnit(
        label: label,
        seated: seated[label]!,
        size: plan.structureConfig.unitSize,
      ),
  ]);
}

DateTime? _millis(int? value) =>
    value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
