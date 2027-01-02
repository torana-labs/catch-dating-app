import 'package:catch_host_app/live/rehearsal/event_rehearsal_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_runtime_adapter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_pages/live_room/event_success_room_map.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether [rehearsal] has seats to practise with: it is under way and its
/// guests are split over more than one table.
bool rehearsalHasRoom(EventRehearsalBootstrap rehearsal) =>
    (rehearsal.session.status == EventRehearsalStatus.running ||
        rehearsal.session.status == EventRehearsalStatus.paused) &&
    {for (final actor in rehearsal.actors) ?actor.layoutUnitId}.length > 1;

/// The live room's own seat map over the made-up guests, to practice moving
/// someone, confirming where they are and letting a fixed seat go. Every
/// move is the rehearsal's own command; no real seat changes.
class EventRehearsalRoomSection extends ConsumerStatefulWidget {
  const EventRehearsalRoomSection({super.key, required this.rehearsal});

  final EventRehearsalBootstrap rehearsal;

  @override
  ConsumerState<EventRehearsalRoomSection> createState() =>
      _EventRehearsalRoomSectionState();
}

class _EventRehearsalRoomSectionState
    extends ConsumerState<EventRehearsalRoomSection> {
  /// What the last move left. The next one can be sent before the rehearsal
  /// itself has come back with it.
  EventRehearsalSession? _moved;

  @override
  void didUpdateWidget(EventRehearsalRoomSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final session = widget.rehearsal.session;
    final before = oldWidget.rehearsal.session;
    // Started over: its revisions count from the beginning again.
    if (session.id != before.id ||
        session.runtimeRevision < before.runtimeRevision) {
      _moved = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rehearsal = widget.rehearsal;
    // A move that waited for its turn is sent even when the room was left.
    final container = ProviderScope.containerOf(context, listen: false);
    final room = buildEventRehearsalRuntimeProjection(
      rehearsal,
      practiceGuestLabel: l10n.hostEventRehearsalChooseGuest,
      latePracticeGuestLabel: l10n.hostEventRehearsalChooseGuest,
    );

    Future<void> move(
      EventSuccessAssignment assignment,
      EventRehearsalSpatialAction action, {
      String? destinationUnitId,
      EventRehearsalSpatialScope? scope,
    }) => EventRehearsalController.spatialMutation.run(container, (tx) async {
      final moved = _moved;
      final session = rehearsal.session;
      _moved = await tx
          .get(eventRehearsalControllerProvider.notifier)
          .controlSpatial(
            session:
                moved != null && moved.runtimeRevision > session.runtimeRevision
                ? moved
                : session,
            actorId: assignment.uid,
            action: action,
            destinationUnitId: destinationUnitId,
            scope: scope,
          );
    });

    return CatchSection(
      key: const ValueKey<String>('rehearsal-room'),
      title: l10n.hostEventRehearsalRoomTitle,
      footer: CatchText(
        l10n.hostEventRehearsalRoomBody,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      children: [
        EventSuccessRoomMap(
          layout: room.layout,
          assignments: room.assignments,
          profiles: room.profiles,
          activityKind: room.event.eventFormat.activityKind,
          showHeader: false,
          onPreview: (assignment) async => rehearsalSeatChoices(
            rehearsal,
            layout: room.layout,
            assignments: room.assignments,
            moving: assignment,
          ),
          onReassign: (assignment, unitId, scope) => move(
            assignment,
            EventRehearsalSpatialAction.reassign,
            destinationUnitId: unitId,
            scope: switch (scope) {
              EventSuccessSpatialScope.thisRound =>
                EventRehearsalSpatialScope.thisRound,
              EventSuccessSpatialScope.pinned =>
                EventRehearsalSpatialScope.pinned,
            },
          ),
          onConfirmPosition: (assignment) =>
              move(assignment, EventRehearsalSpatialAction.confirmPosition),
          onReleasePinned: (assignment) =>
              move(assignment, EventRehearsalSpatialAction.releasePinned),
        ),
      ],
    );
  }
}

/// Where [moving] may go, under the live room's rules: not to a full table,
/// and not beside someone they are kept apart from.
List<EventSuccessSpatialDestination> rehearsalSeatChoices(
  EventRehearsalBootstrap rehearsal, {
  required EventSuccessLayout layout,
  required List<EventSuccessAssignment> assignments,
  required EventSuccessAssignment moving,
}) {
  final apart = {
    for (final actor in rehearsal.actors)
      if (actor.actorId == moving.uid)
        ...actor.keepApartActorIds
      else if (actor.keepApartActorIds.contains(moving.uid))
        actor.actorId,
  };
  return [
    for (final unit in layout.units)
      if (unit.id != moving.layoutUnitId)
        () {
          final seated = {
            for (final assignment in assignments)
              if (assignment.layoutUnitId == unit.id) assignment.uid,
          };
          final reason = seated.any(apart.contains)
              ? EventSuccessSpatialDestinationReason.safetyKeepApart
              : seated.length >= unit.capacity
              ? EventSuccessSpatialDestinationReason.capacity
              : null;
          return EventSuccessSpatialDestination(
            unitId: unit.id,
            valid: reason == null,
            reason: reason,
            recommendedScope: null,
          );
        }(),
  ];
}
