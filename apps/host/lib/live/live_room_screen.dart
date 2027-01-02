import 'dart:math';

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_room_body.dart';
import 'package:catch_host_app/live/live_room_map_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_pages/live_room/event_success_room_map.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The live console's Room view, from the console's own controller: who is
/// seated where and who still needs a place, with the seat map and its
/// moves when the night has a saved layout. The console's screen draws the
/// frame around it.
class HostLiveRoomSection extends ConsumerStatefulWidget {
  const HostLiveRoomSection({super.key, required this.event});

  final Event event;

  @override
  ConsumerState<HostLiveRoomSection> createState() =>
      _HostLiveRoomSectionState();
}

class _HostLiveRoomSectionState extends ConsumerState<HostLiveRoomSection> {
  /// The plan's revision after the last move. The next move can be sent
  /// before the plan itself has come back with it.
  int _movedTo = 0;

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    // A move that waited for its turn is sent even when the room was left.
    final container = ProviderScope.containerOf(context, listen: false);
    final state = ref.watch(hostLiveControllerProvider(event));
    // One seat move through the existing spatial control, fenced on the
    // plan's live-control revision. The map says why one did not go through.
    Future<EventSuccessSpatialActionResult> move(
      HostLiveRoomMap map,
      EventSuccessSpatialAction action,
      EventSuccessAssignment assignment, {
      String? destinationUnitId,
      EventSuccessSpatialScope? scope,
    }) async {
      final result = await EventSuccessController.spatialControlMutation.run(
        container,
        (tx) => tx
            .get(eventSuccessControllerProvider.notifier)
            .controlSpatialPlacement(
              eventId: event.id,
              expectedRevision: max(map.revision, _movedTo),
              action: action,
              moduleId: assignment.moduleId,
              uid: assignment.uid,
              destinationUnitId: destinationUnitId,
              scope: scope,
            ),
      );
      _movedTo = max(_movedTo, result.revision);
      return result;
    }

    final roomMap = ref.watch(hostLiveRoomMapProvider(event));
    final seats = roomMap.hasError
        ? const <EventSuccessAssignment>[]
        : roomMap.value?.assignments ?? const <EventSuccessAssignment>[];
    return HostLiveRoomBody(
      state: state,
      placedOnMap: seats.isEmpty
          ? null
          : seats.where((seat) => seat.layoutUnitId != null).length,
      seatMap: switch (roomMap.value) {
        _ when roomMap.hasError => CatchLocalizedErrorBanner(
          roomMap.error!,
          key: const ValueKey<String>('host-live-room-map-error'),
          title: context.l10n.eventRoomMapFailed,
          context: AppErrorContext.event,
          onRetry: () => ref.retryFailedReads(
            roomMap.error,
            composition: hostLiveRoomMapProvider(event),
          ),
        ),
        final map? when map.assignments.isNotEmpty => EventSuccessRoomMap(
          key: const ValueKey<String>('host-live-room-map'),
          layout: map.layout,
          assignments: map.assignments,
          profiles: map.profiles,
          activityKind: event.activityKind,
          onPreview: (assignment) => move(
            map,
            EventSuccessSpatialAction.previewReassignment,
            assignment,
          ).then((result) => result.destinations),
          onReassign: (assignment, unitId, scope) => move(
            map,
            EventSuccessSpatialAction.reassign,
            assignment,
            destinationUnitId: unitId,
            scope: scope,
          ),
          onConfirmPosition: (assignment) =>
              move(map, EventSuccessSpatialAction.confirmPosition, assignment),
          onReleasePinned: (assignment) =>
              move(map, EventSuccessSpatialAction.releasePinned, assignment),
        ),
        _ => null,
      },
    );
  }
}
