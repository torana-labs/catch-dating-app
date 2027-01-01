import 'package:catch_consumer_app/companion/reveal/event_success_countdown_surface.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_group_rotation_row_list.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_pod_assignment_section.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_clock_mixin.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_copy.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_round_stepper.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_waiting_notice.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_rotation_row_list.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_standings_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventSuccessAttendeeRevealSurface extends StatefulWidget {
  const EventSuccessAttendeeRevealSurface({
    super.key,
    required this.plan,
    required this.kind,
    required this.assignment,
    this.standings,
    required this.peerProfiles,
    required this.peersLoading,
    required this.optedOut,
    this.isSavingOptOut = false,
    this.onIncludeChanged,
    this.now,
  });

  final EventSuccessPlan plan;
  final EventSuccessRevealAssignmentKind kind;
  final EventSuccessAssignment? assignment;
  final EventSuccessStandings? standings;
  final List<PublicProfile> peerProfiles;
  final bool peersLoading;
  final bool optedOut;
  final bool isSavingOptOut;
  final ValueChanged<bool>? onIncludeChanged;
  final DateTime? now;

  @override
  State<EventSuccessAttendeeRevealSurface> createState() =>
      _EventSuccessAttendeeRevealSurfaceState();
}

class _EventSuccessAttendeeRevealSurfaceState
    extends State<EventSuccessAttendeeRevealSurface>
    with EventSuccessRevealClockMixin<EventSuccessAttendeeRevealSurface> {
  @override
  bool get revealClockEnabled =>
      widget.now == null &&
      widget.plan.isRevealCountdownRunning(DateTime.now());
  @override
  Widget build(BuildContext context) {
    final tickNow = revealClockNow;
    final referenceNow = widget.now ?? tickNow;
    final assigned = widget.assignment;
    final isStandings =
        widget.kind == EventSuccessRevealAssignmentKind.standings;
    final groupSlots =
        assigned?.groupRotationSlots ?? const <EventSuccessGroupRotationSlot>[];
    final roundCount = isStandings
        ? widget.standings?.rounds.length ?? 0
        : assigned == null
        ? 0
        : widget.kind == EventSuccessRevealAssignmentKind.rotations
        ? assigned.rotationSlots.length
        : groupSlots.isNotEmpty
        ? groupSlots.length
        : 1;
    final revealedThrough = widget.plan.revealedThroughRoundIndex(referenceNow);
    final standingRound = widget.standings?.throughRound(revealedThrough);
    final activeRound = eventSuccessRevealSafeRoundIndex(
      widget.plan.activeRevealRoundIndex,
      roundCount,
    );
    final hasPayload = isStandings
        ? widget.standings != null
        : assigned != null;
    final isCountingDown =
        hasPayload && widget.plan.isRevealCountdownRunning(referenceNow);
    final visibleSlots = assigned == null
        ? const <EventSuccessRotationSlot>[]
        : assigned.rotationSlots
              .where(
                (slot) =>
                    widget.plan.isRoundRevealed(slot.roundIndex, referenceNow),
              )
              .toList(growable: false);
    final visibleGroupSlots = groupSlots
        .where(
          (slot) => widget.plan.isRoundRevealed(slot.roundIndex, referenceNow),
        )
        .toList(growable: false);
    final podVisible =
        assigned != null &&
        widget.kind == EventSuccessRevealAssignmentKind.microPods &&
        groupSlots.isEmpty &&
        widget.plan.isRoundRevealed(0, referenceNow);
    final showAssignment = isStandings
        ? standingRound != null
        : widget.kind == EventSuccessRevealAssignmentKind.rotations
        ? visibleSlots.isNotEmpty
        : groupSlots.isNotEmpty
        ? visibleGroupSlots.isNotEmpty
        : podVisible;
    final title = _attendeeTitle(
      assigned: assigned,
      standings: widget.standings,
      showAssignment: showAssignment,
      isCountingDown: isCountingDown,
      remainingSeconds: eventSuccessRevealRemainingSeconds(
        widget.plan,
        referenceNow,
      ),
    );
    final profilesByUid = {
      for (final profile in widget.peerProfiles) profile.uid: profile,
    };
    final l10n = context.l10n;
    final payload = hasPayload && !widget.optedOut
        ? (isCountingDown
              ? EventSuccessCountdownSurface(
                  plan: widget.plan,
                  now: referenceNow,
                  kind: widget.kind,
                  clue: isStandings
                      ? 'Everyone sees the standings together.'
                      : _attendeeClue(assigned!, activeRound),
                )
              : !showAssignment
              ? EventSuccessRevealWaitingNotice(kind: widget.kind)
              : isStandings
              ? EventSuccessStandingsSection(
                  entries: standingRound!.entries,
                  unitOutcome: widget.standings!.unitOutcome,
                )
              : widget.kind == EventSuccessRevealAssignmentKind.rotations
              ? EventSuccessRotationRowList(
                  slots: visibleSlots,
                  profilesByUid: profilesByUid,
                  peersLoading: widget.peersLoading,
                )
              : groupSlots.isNotEmpty
              ? EventSuccessGroupRotationRowList(
                  slots: visibleGroupSlots,
                  profilesByUid: profilesByUid,
                  peersLoading: widget.peersLoading,
                )
              : EventSuccessPodAssignmentSection(
                  assignment: assigned!,
                  peerProfiles: widget.peerProfiles,
                  peersLoading: widget.peersLoading,
                ))
        : null;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              align: CatchStackAlign.center,
              children: [
                CatchBadge.live(label: widget.kind.label(l10n)),
                if (hasPayload)
                  CatchBadge(
                    label: isCountingDown
                        ? l10n.eventSuccessEventSuccessLiveRevealAttendeeLabelUnlocking
                        : showAssignment
                        ? l10n.eventSuccessEventSuccessLiveRevealAttendeeLabelRevealed
                        : l10n.eventSuccessEventSuccessLiveRevealAttendeeLabelWaiting,
                    tone: showAssignment
                        ? CatchBadgeTone.success
                        : isCountingDown
                        ? CatchBadgeTone.warning
                        : CatchBadgeTone.neutral,
                  ),
              ],
            ),
            CatchText(title, variant: CatchTextVariant.displaySm),
            CatchText(
              _attendeeSubtitle(
                assigned: assigned,
                standings: widget.standings,
                showAssignment: showAssignment,
                isCountingDown: isCountingDown,
              ),
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        ?payload,
        if (payload != null && roundCount > 1)
          EventSuccessRevealRoundStepper(
            roundCount: roundCount,
            activeRoundIndex: activeRound,
            revealedThrough: revealedThrough,
          ),
        if (!isStandings)
          CatchButton(
            label: widget.optedOut
                ? eventSuccessRevealJoinLabel(widget.kind)
                : eventSuccessRevealSkipLabel(widget.kind),
            variant: widget.optedOut
                ? CatchButtonVariant.primary
                : CatchButtonVariant.secondary,
            status: widget.isSavingOptOut
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: widget.isSavingOptOut || widget.onIncludeChanged == null
                ? null
                : () => widget.onIncludeChanged!(widget.optedOut),
            fullWidth: true,
          ),
      ],
    );
  }

  String _attendeeTitle({
    required EventSuccessAssignment? assigned,
    required EventSuccessStandings? standings,
    required bool showAssignment,
    required bool isCountingDown,
    required int remainingSeconds,
  }) {
    if (widget.kind == EventSuccessRevealAssignmentKind.standings) {
      if (standings == null) return 'The standings aren’t ready yet';
      if (isCountingDown) return 'Standings in ${remainingSeconds}s';
      if (showAssignment) return 'Standings';
      return 'Waiting for the host';
    }
    if (widget.optedOut) {
      return widget.kind == EventSuccessRevealAssignmentKind.rotations
          ? 'You’re not being paired up'
          : 'You’re not in a group';
    }
    if (assigned == null) {
      return 'Your ${widget.kind.assignmentNoun} is coming';
    }
    if (isCountingDown) return 'Ready in ${remainingSeconds}s';
    if (showAssignment) {
      if (widget.kind == EventSuccessRevealAssignmentKind.rotations) {
        return assigned.displayTitle;
      }
      return assigned.displayTitle;
    }
    return 'Waiting for the host';
  }

  String _attendeeSubtitle({
    required EventSuccessAssignment? assigned,
    required EventSuccessStandings? standings,
    required bool showAssignment,
    required bool isCountingDown,
  }) {
    if (widget.kind == EventSuccessRevealAssignmentKind.standings) {
      if (assigned == null && standings == null) {
        return 'They show up here once this round is scored.';
      }
      if (isCountingDown) {
        return 'Everyone sees them at the same moment.';
      }
      if (showAssignment) {
        return 'These count every round shown so far.';
      }
      return 'Scores stay hidden until the host shows them.';
    }
    if (widget.optedOut) {
      return widget.kind == EventSuccessRevealAssignmentKind.rotations
          ? 'The host won’t pair you with anyone. Tap below to change that.'
          : 'The host won’t put you in a group. Tap below to change that.';
    }
    if (assigned == null) {
      return 'The host shares the ${widget.kind.assignmentNounPlural} once everyone is ready.';
    }
    if (isCountingDown) {
      return 'Everyone sees theirs at the same moment.';
    }
    if (showAssignment) {
      return assigned.displaySubtitle ??
          'Find them and say hello.';
    }
    return 'You’ll see it when the host shows everyone.';
  }

  String _attendeeClue(EventSuccessAssignment assignment, int activeRound) {
    if (widget.kind == EventSuccessRevealAssignmentKind.microPods) {
      final slot = eventSuccessRevealGroupSlotForRound(assignment, activeRound);
      if (slot != null) {
        return 'You’re in ${slot.unitLabel}. The names come next.';
      }
      return 'You’re in ${assignment.label}. The names come next.';
    }
    final slot = eventSuccessRevealSlotForRound(assignment, activeRound);
    if (slot == null) {
      return 'Your next partner is ready.';
    }
    return eventSuccessRevealCompatibilityExplanation(slot.compatibility);
  }
}
