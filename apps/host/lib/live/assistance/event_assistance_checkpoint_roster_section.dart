import 'package:catch_host_app/live/assistance/event_assistance_people_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Everyone who left with the group, each to be marked as seen at this stop.
/// Nobody drops out of the list, not even a guest who can't be shown.
class EventAssistanceCheckpointRosterSection extends StatelessWidget {
  const EventAssistanceCheckpointRosterSection({
    super.key,
    required this.members,
    required this.names,
    required this.selectedIds,
    required this.onChanged,
  });
  final List<AssistanceCheckpointMember> members;
  final Map<String, String> names;
  final Set<String> selectedIds;

  /// Null when this host can only look.
  final ValueChanged<Set<String>>? onChanged;

  void _toggle(String id) {
    final next = {...selectedIds};
    if (!next.remove(id)) next.add(id);
    onChanged!(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return EventAssistancePeopleSection(
      people: [
        for (final member in members)
          (
            name:
                names[member.attendeeId] ??
                l10n.eventAssistanceCheckpointUnknownGuest,
            row: CatchPersonRow.pick(
              key: ValueKey('checkpoint.guest.${member.attendeeId}'),
              name: names[member.attendeeId],
              support: _checkpointGuestDetail(
                l10n,
                member,
                named: names.containsKey(member.attendeeId),
                selected: selectedIds.contains(member.attendeeId),
              ),
              selected: selectedIds.contains(member.attendeeId),
              onChanged:
                  onChanged != null &&
                      names.containsKey(member.attendeeId) &&
                      (member.canAddObservation || member.accountedFor)
                  ? (_) => _toggle(member.attendeeId)
                  : null,
            ),
          ),
      ],
    );
  }
}

String _checkpointGuestDetail(
  AppLocalizations l10n,
  AssistanceCheckpointMember member, {
  required bool named,
  required bool selected,
}) => !named
    ? l10n.eventAssistanceCheckpointUnknownGuest
    : !member.canAddObservation
    ? l10n.eventAssistanceCheckpointVisitChanged
    : member.accountedFor
    ? selected
          ? l10n.eventAssistanceCheckpointEarlierObservation
          : l10n.eventAssistanceCheckpointRemovingObservation
    : selected
    ? l10n.eventAssistanceCheckpointSelectedObservation
    : l10n.eventAssistanceCheckpointNotObserved;
