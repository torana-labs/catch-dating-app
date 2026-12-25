import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/create/pending_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's saved places by name. Choosing one closes the sheet with
/// it; Remove takes one off the list.
class CreateSavedPlacesSheet extends StatelessWidget {
  const CreateSavedPlacesSheet({
    super.key,
    required this.venues,
    required this.onRemove,
  });

  final List<OrganizerEventVenue> venues;

  /// Null while one is being removed.
  final ValueChanged<OrganizerEventVenue>? onRemove;

  @override
  Widget build(BuildContext context) {
    final onRemove = this.onRemove;
    return CatchSheet.standard(
      title: PendingCreateCopy.hostCreateSavedPlaces,
      child: CatchStack(
        gap: CatchStackGap.none,
        children: [
          for (final venue in venues)
            CatchIndexRow(
              key: ValueKey<String>('saved-place-${venue.venueId}'),
              title: venue.label,
              subtitle: venue.meetingLocation.address,
              density: CatchIndexRowSize.compact,
              onTap: () => Navigator.of(context).pop(venue),
              end: CatchRowEnd.action(
                key: ValueKey<String>('saved-place-remove-${venue.venueId}'),
                label: PendingCreateCopy.hostCreateSavedPlaceRemove,
                semanticLabel:
                    PendingCreateCopy.hostCreateSavedPlaceRemoveNamed(
                      place: venue.label,
                    ),
                onPressed: onRemove == null ? null : () => onRemove(venue),
              ),
            ),
        ],
      ),
    );
  }
}
