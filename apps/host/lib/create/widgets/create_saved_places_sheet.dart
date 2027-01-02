import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's saved places by name. Choosing one closes the sheet with
/// it. Edit gives every place a Remove button instead.
class CreateSavedPlacesSheet extends StatefulWidget {
  const CreateSavedPlacesSheet({
    super.key,
    required this.venues,
    required this.onRemove,
    this.removing = false,
    this.error,
  });

  final List<OrganizerEventVenue> venues;

  final ValueChanged<OrganizerEventVenue> onRemove;

  /// The one whose Remove was pressed is being taken off.
  final bool removing;

  /// Why the last one could not be removed.
  final Object? error;

  @override
  State<CreateSavedPlacesSheet> createState() => _CreateSavedPlacesSheetState();
}

class _CreateSavedPlacesSheetState extends State<CreateSavedPlacesSheet> {
  bool _editing = false;
  String? _pressedId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            for (final venue in widget.venues)
              if (_editing)
                CatchTaskRow.action(
                  key: ValueKey<String>('saved-place-${venue.venueId}'),
                  title: venue.label,
                  support: venue.meetingLocation.address,
                  action: CatchRowEndAction(
                    key: ValueKey<String>(
                      'saved-place-remove-${venue.venueId}',
                    ),
                    label: l10n.hostCreateSavedPlaceRemove,
                    semanticLabel: l10n.hostCreateSavedPlaceRemoveNamed(
                      place: venue.label,
                    ),
                    busy: widget.removing && _pressedId == venue.venueId,
                    onPressed: () {
                      if (widget.removing) return;
                      setState(() => _pressedId = venue.venueId);
                      widget.onRemove(venue);
                    },
                  ),
                )
              else
                CatchLinkRow(
                  key: ValueKey<String>('saved-place-${venue.venueId}'),
                  title: venue.label,
                  support: venue.meetingLocation.address,
                  onTap: () => Navigator.of(context).pop(venue),
                ),
          ],
        ),
      ],
      title: l10n.hostCreateSavedPlaces,
      action: CatchSectionAction(
        label: _editing
            ? l10n.sharedActionDone
            : l10n.hostCreateSavedPlacesEdit,
        onPressed: () => setState(() => _editing = !_editing),
      ),
      error: switch (widget.error) {
        final error? => appErrorMessage(
          error,
          l10n: l10n,
          context: AppErrorContext.event,
        ),
        null => null,
      },
    );
  }
}
