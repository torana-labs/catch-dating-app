part of 'event_success_room_map.dart';

class EventSuccessAttendeeSpatialRow extends StatelessWidget {
  const EventSuccessAttendeeSpatialRow({
    super.key,
    required this.assignment,
    required this.profile,
    required this.selected,
    required this.pending,
    required this.canDrag,
    required this.unitLabel,
    required this.onSelect,
  });
  final EventSuccessAssignment assignment;
  final PublicProfile? profile;
  final bool selected;
  final bool pending;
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
    final row = CatchIndexRow(
      leading: CatchAvatar.system(
        size: CatchAvatarSize.md,
        name: name,
        imageUrl: profile?.primaryPhotoThumbnailUrl,
      ),
      title: name,
      subtitle: unitLabel,
      badge: placed
          ? CatchIndexRowBadge(
              label: confirmed
                  ? context.l10n.eventSuccessRoomMapConfirmed
                  : context.l10n.eventSuccessRoomMapAssigned,
              tone: confirmed ? CatchBadgeTone.success : CatchBadgeTone.brand,
            )
          : null,
      selected: selected,
      density: CatchIndexRowSize.regular,
      end: const CatchRowEnd.opens(),
      onTap: pending ? null : () => unawaited(onSelect(assignment)),
    );
    return CatchDragSurface<String>(
      data: assignment.uid,
      enabled: canDrag && selected,
      child: row,
    );
  }
}
