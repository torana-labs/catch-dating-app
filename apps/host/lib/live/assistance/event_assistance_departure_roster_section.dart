import 'package:catch_host_app/live/assistance/event_assistance_people_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_departure_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Who left with the group, picked by the host. Being checked in picks nobody.
class EventAssistanceDepartureRosterSection extends StatelessWidget {
  const EventAssistanceDepartureRosterSection({
    super.key,
    required this.guests,
    required this.selectedIds,
    required this.onChanged,
  });

  /// The most people one departure takes.
  static const _most = 1000;
  final List<EventAssistanceDepartureGuest> guests;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onChanged;

  void _toggle(String id) {
    final next = {...selectedIds};
    if (!next.remove(id)) next.add(id);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return EventAssistancePeopleSection(
      title: l10n.eventAssistanceDepartureSelected(count: selectedIds.length),
      note: selectedIds.isEmpty
          ? l10n.eventAssistanceDepartureNobody
          : l10n.eventAssistanceDepartureRosterBody,
      people: [
        for (final guest in guests)
          (
            name: guest.name,
            row: CatchPersonRow.pick(
              key: ValueKey('departure.guest.${guest.id}'),
              name: guest.name,
              selected: selectedIds.contains(guest.id),
              onChanged:
                  selectedIds.length < _most || selectedIds.contains(guest.id)
                  ? (_) => _toggle(guest.id)
                  : null,
            ),
          ),
      ],
    );
  }
}
