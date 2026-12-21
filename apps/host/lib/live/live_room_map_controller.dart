import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_models.dart';
import 'package:catch_formats/domain/event_success_playbooks/modules.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'live_room_map_controller.g.dart';

/// Tonight's room as the seat map draws it: the saved layout, who sits
/// where in the step on now, their names, and the plan's fence for a move.
@immutable
class HostLiveRoomMap {
  const HostLiveRoomMap({
    required this.layout,
    required this.assignments,
    required this.revision,
    this.profiles = const <PublicProfile>[],
  });

  final EventSuccessLayout layout;

  /// Rotation seats while a rotation step is on, table seats otherwise.
  final List<EventSuccessAssignment> assignments;
  final List<PublicProfile> profiles;

  /// The plan's live-control revision every move is fenced on.
  final int revision;
}

/// Whether [plan] seats guests by a saved room layout: a layout and units
/// smaller than the whole group.
bool hostLiveSeatsByLayout(EventSuccessPlan? plan) =>
    plan?.layoutId != null &&
    plan?.structureConfig.unitKind != EventSuccessUnitKind.wholeGroup;

/// The seat map for [event]: null data when the night has no saved layout,
/// and the layout's and the seats' own loading or failure otherwise, so a
/// seat read that failed is not drawn as an empty room. It reads the plan,
/// the selected layout, the group and rotation assignments and the seated
/// guests' names through the listeners and profile read the old console
/// used.
@riverpod
CatchAsyncState<HostLiveRoomMap?> hostLiveRoomMap(Ref ref, Event event) {
  // The console itself waits for the plan or shows its failure; until it
  // answers, the night has no seat map to offer.
  final plan = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  ).value;
  final layoutId = plan?.layoutId;
  if (plan == null || layoutId == null || !hostLiveSeatsByLayout(plan)) {
    return const CatchAsyncState.data(null);
  }
  final layoutRead = catchAsyncStateFromAsyncValue(
    ref.watch(
      watchEventSuccessSelectedLayoutProvider(
        organizerId: event.organizerId,
        layoutId: layoutId,
      ),
    ),
  );
  final groupsRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessAssignmentsProvider(event.id)),
  );
  final rotationsRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessRotationAssignmentsProvider(event.id)),
  );
  for (final read in <CatchAsyncState<Object?>>[
    layoutRead,
    groupsRead,
    rotationsRead,
  ]) {
    if (read.hasError) return CatchAsyncState.error(read.error);
  }
  if (layoutRead.isLoading || groupsRead.isLoading || rotationsRead.isLoading) {
    return const CatchAsyncState.loading();
  }
  final layout = layoutRead.value;
  if (layout == null) return const CatchAsyncState.data(null);
  final groups = groupsRead.value ?? const <EventSuccessAssignment>[];
  final rotations = rotationsRead.value ?? const <EventSuccessAssignment>[];
  final assignments = hostLiveRoomSeats(
    steps: EventSuccessRuntime(
      plan: plan,
      event: event,
      now: event.startTime,
    ).runOfShowSteps,
    activeStepIndex: plan.activeStepIndex,
    groups: groups,
    rotations: rotations,
  );
  final uids = <String>{
    for (final assignment in assignments) ...[
      assignment.uid,
      ...assignment.allPeerUids,
    ],
  }.toList();
  final key = eventSuccessPeerUidsKey(uids);
  // Names are details: a seat shows its guest's initials until they load.
  final profiles = key.isEmpty
      ? const <PublicProfile>[]
      : catchAsyncStateFromAsyncValue(
              ref.watch(eventSuccessAssignmentPeerProfilesProvider(key)),
            ).value ??
            const <PublicProfile>[];
  return CatchAsyncState.data(
    HostLiveRoomMap(
      layout: layout,
      assignments: assignments,
      profiles: profiles,
      revision: plan.liveControlRevision,
    ),
  );
}

/// The seats the map shows: rotation seats while the step on now runs
/// guided rotations and they exist, table seats otherwise.
List<EventSuccessAssignment> hostLiveRoomSeats({
  required List<EventRunOfShowStep> steps,
  required int activeStepIndex,
  required List<EventSuccessAssignment> groups,
  required List<EventSuccessAssignment> rotations,
}) {
  final rotating =
      steps.isNotEmpty &&
      steps[activeStepIndex.clamp(0, steps.length - 1)].moduleIds.contains(
        EventSuccessModuleCatalog.guidedRotations.id,
      );
  return rotating && rotations.isNotEmpty ? rotations : groups;
}
