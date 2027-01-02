part of 'event_success_room_map.dart';

class EventSuccessAttendeeSpatialRow extends StatelessWidget {
  const EventSuccessAttendeeSpatialRow({
    super.key,
    required this.assignment,
    required this.profile,
    required this.confirming,
    required this.selected,
    required this.canDrag,
    required this.unitLabel,
    required this.onSelect,
  });
  final EventSuccessAssignment assignment;
  final PublicProfile? profile;

  /// The host has begun to confirm who sits where.
  final bool confirming;
  final bool selected;
  final bool canDrag;

  /// The name on the map of where they are placed; null when nowhere.
  final String? unitLabel;
  final Future<void> Function(EventSuccessAssignment assignment) onSelect;
  @override
  Widget build(BuildContext context) {
    final placed = assignment.layoutUnitId != null;
    final confirmed =
        assignment.confirmedLayoutUnitId == assignment.layoutUnitId;
    final name = profile?.name ?? assignment.displayTitle;
    final row = CatchPersonRow(
      name: name,
      imageUrl: profile?.primaryPhotoThumbnailUrl,
      support: unitLabel,
      // Most guests are placed and confirmed, so only the others say so.
      badge: switch ((placed, confirmed)) {
        (false, _) => CatchIndexRowBadge(
          label: context.l10n.eventSuccessRoomMapNotPlaced,
          tone: CatchBadgeTone.warning,
        ),
        (true, false) when confirming => CatchIndexRowBadge(
          label: context.l10n.eventSuccessRoomMapNotConfirmed,
        ),
        _ => null,
      },
      selected: selected,
      onTap: () => unawaited(onSelect(assignment)),
    );
    return CatchDragSurface<String>(
      data: assignment.uid,
      enabled: canDrag && selected,
      child: row,
    );
  }
}
