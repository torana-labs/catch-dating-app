import 'package:catch_consumer_app/companion/companion_moment_surface.dart';
import 'package:catch_consumer_app/companion/companion_people_row.dart';
import 'package:catch_consumer_app/companion/companion_schedule_step.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_countdown_indicator.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_clock_mixin.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_copy.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_standings_section.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The shared reveal on the colored card: what is coming and the seconds
/// left, then the partner, the group or the standings themselves.
class EventSuccessAttendeeRevealSurface extends StatefulWidget {
  const EventSuccessAttendeeRevealSurface({
    super.key,
    required this.event,
    required this.plan,
    required this.kind,
    required this.color,
    required this.assignment,
    this.standings,
    required this.peerProfiles,
    required this.peersLoading,
    required this.optedOut,
    required this.now,
    this.clock,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessRevealAssignmentKind kind;
  final CatchSurfaceColor color;
  final EventSuccessAssignment? assignment;
  final EventSuccessStandings? standings;
  final List<PublicProfile> peerProfiles;
  final bool peersLoading;
  final bool optedOut;
  final DateTime now;

  /// Reads the time while the countdown runs; without it the surface stands at
  /// [now].
  final DateTime Function()? clock;

  @override
  State<EventSuccessAttendeeRevealSurface> createState() =>
      _EventSuccessAttendeeRevealSurfaceState();
}

class _EventSuccessAttendeeRevealSurfaceState
    extends State<EventSuccessAttendeeRevealSurface>
    with EventSuccessRevealClockMixin<EventSuccessAttendeeRevealSurface> {
  DateTime _readClock() => widget.clock?.call() ?? widget.now;

  @override
  bool get revealClockEnabled =>
      widget.clock != null &&
      widget.plan.isRevealCountdownRunning(_readClock());

  @override
  Widget build(BuildContext context) {
    final now = _readClock();
    final l10n = context.l10n;
    final plan = widget.plan;
    final assigned = widget.assignment;
    final rotations = widget.kind == EventSuccessRevealAssignmentKind.rotations;
    final standings = widget.kind == EventSuccessRevealAssignmentKind.standings;
    final next = switch (widget.kind) {
      EventSuccessRevealAssignmentKind.microPods =>
        l10n.companionRevealNextGroup,
      EventSuccessRevealAssignmentKind.rotations =>
        l10n.companionRevealNextPartner,
      EventSuccessRevealAssignmentKind.standings =>
        l10n.companionRevealStandings,
    };

    if (!standings && widget.optedOut) {
      return CompanionMomentSurface(
        color: widget.color,
        title: rotations
            ? l10n.eventSuccessEventSuccessCompanionLiveCardsTextTimedRotationsPausedFor
            : l10n.eventSuccessEventSuccessCompanionLiveCardsTextStarterGroupsPausedFor,
        body: l10n.eventSuccessEventSuccessCompanionLiveCardsTextYouWonTBe,
      );
    }
    final waiting = CompanionMomentSurface(
      color: widget.color,
      title: next,
      body: l10n.companionRevealWaiting,
    );
    if (standings ? widget.standings == null : assigned == null) return waiting;

    if (plan.isRevealCountdownRunning(now)) {
      final seconds = eventSuccessRevealRemainingSeconds(plan, now);
      return CompanionMomentSurface(
        color: widget.color,
        title: next,
        body: l10n.companionRevealTogether,
        child: CatchStack(
          children: [
            EventSuccessCountdownIndicator(
              seconds: seconds,
              progress: plan.revealProgress(now),
            ),
            if (assigned != null) CatchText(_clue(assigned)),
          ],
        ),
      );
    }

    if (standings) {
      final round = widget.standings!.throughRound(
        plan.revealedThroughRoundIndex(now),
      );
      if (round == null) return waiting;
      return CompanionMomentSurface(
        color: widget.color,
        title: next,
        child: EventSuccessStandingsSection(
          entries: round.entries,
          unitOutcome: widget.standings!.unitOutcome,
        ),
      );
    }

    final profilesByUid = {
      for (final profile in widget.peerProfiles) profile.uid: profile,
    };
    final privacyLine = l10n
        .eventSuccessEventSuccessCompanionScreenStateVisiblecopyOnlyYourOwnAssignment;
    if (rotations) {
      final games = [
        for (final slot in assigned!.rotationSlots)
          if (plan.isRoundRevealed(slot.roundIndex, now)) slot,
      ]..sort((a, b) => b.roundIndex.compareTo(a.roundIndex));
      final game = games.firstOrNull;
      if (game == null) return waiting;
      return CompanionMomentSurface(
        color: widget.color,
        kicker: companionRoundTime(
          l10n,
          widget.event,
          round: game.label,
          startsAt: game.startsAt,
          endsAt: game.endsAt,
        ),
        title: widget.peersLoading
            ? next
            : l10n.companionRevealPartner(
                name:
                    profilesByUid[game.peerUid]?.name ??
                    l10n.eventSuccessEventSuccessCompanionLiveCardsVisiblecopyPartner,
              ),
        body: widget.peersLoading
            ? null
            : companionGameOpponents(l10n, game, profilesByUid),
        child: CatchStack(
          children: [
            CatchText(
              eventSuccessRevealCompatibilityExplanation(game.compatibility),
            ),
            if (!widget.peersLoading && games.length > 1)
              CatchTimelineList(
                steps: [
                  for (final earlier in games.skip(1))
                    CompanionScheduleStep.game(
                      l10n,
                      event: widget.event,
                      slot: earlier,
                      profilesByUid: profilesByUid,
                      now: now,
                    ),
                ],
              ),
          ],
        ),
      );
    }

    if (assigned!.groupRotationSlots.isEmpty) {
      if (!plan.isRoundRevealed(0, now)) return waiting;
      return CompanionMomentSurface(
        color: widget.color,
        title: assigned.displayTitle,
        body: l10n
            .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyValue1People(
              value1: assigned.peerUids.length + 1,
            ),
        privacyLine: privacyLine,
        child: CompanionPeopleRow(
          loading: widget.peersLoading,
          profiles: widget.peerProfiles,
        ),
      );
    }

    final groups = [
      for (final slot in assigned.groupRotationSlots)
        if (plan.isRoundRevealed(slot.roundIndex, now)) slot,
    ]..sort((a, b) => b.roundIndex.compareTo(a.roundIndex));
    final group = groups.firstOrNull;
    if (group == null) return waiting;
    return CompanionMomentSurface(
      color: widget.color,
      kicker: companionRoundTime(
        l10n,
        widget.event,
        round: group.label,
        startsAt: group.startsAt,
        endsAt: group.endsAt,
      ),
      title: group.unitLabel,
      body: eventSuccessRevealCompatibilityExplanation(group.compatibility),
      privacyLine: privacyLine,
      child: CatchStack(
        children: [
          CompanionPeopleRow(
            loading: widget.peersLoading,
            profiles: [for (final uid in group.peerUids) ?profilesByUid[uid]],
          ),
          if (!widget.peersLoading && groups.length > 1)
            CatchTimelineList(
              steps: [
                for (final earlier in groups.skip(1))
                  CompanionScheduleStep.group(
                    l10n,
                    event: widget.event,
                    slot: earlier,
                    profilesByUid: profilesByUid,
                    now: now,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String _clue(EventSuccessAssignment assignment) {
    final round = widget.plan.activeRevealRoundIndex;
    if (widget.kind == EventSuccessRevealAssignmentKind.microPods) {
      final label =
          eventSuccessRevealGroupSlotForRound(assignment, round)?.unitLabel ??
          assignment.label;
      return 'You’re in $label. The names come next.';
    }
    final slot = eventSuccessRevealSlotForRound(assignment, round);
    return slot == null
        ? 'Your next partner is ready.'
        : eventSuccessRevealCompatibilityExplanation(slot.compatibility);
  }
}
