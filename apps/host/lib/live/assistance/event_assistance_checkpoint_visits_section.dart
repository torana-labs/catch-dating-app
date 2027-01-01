import 'package:catch_host_app/live/assistance/event_assistance_people_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_form.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Everyone who left with the group and was not seen at the stop, also those
/// who came back or went home. What happened to a guest never takes them out.
class EventAssistanceCheckpointVisitsSection extends StatelessWidget {
  const EventAssistanceCheckpointVisitsSection({
    super.key,
    required this.members,
    required this.names,
    required this.reviewableGuestIds,
    required this.onReview,
  });
  final List<AssistanceCheckpointMember> members;
  final Map<String, String> names;
  final Set<String> reviewableGuestIds;
  final ValueChanged<String>? onReview;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return EventAssistancePeopleSection(
      title: l10n.eventAssistanceCheckpointVisitsTitle,
      note: l10n.eventAssistanceCheckpointVisitsBody,
      people: [
        for (final member in members)
          if (!member.accountedFor)
            (
              name:
                  names[member.attendeeId] ??
                  l10n.eventAssistanceCheckpointUnknownGuest,
              row: CatchPersonRow(
                key: ValueKey('checkpoint.visit.${member.attendeeId}'),
                name: names[member.attendeeId],
                support: names.containsKey(member.attendeeId)
                    ? _whatHappened(l10n, member)
                    : l10n.eventAssistanceCheckpointUnknownGuest,
                onTap:
                    onReview != null &&
                        reviewableGuestIds.contains(member.attendeeId)
                    ? () => onReview!(member.attendeeId)
                    : null,
              ),
            ),
      ],
    );
  }

  String _whatHappened(
    AppLocalizations l10n,
    AssistanceCheckpointMember member,
  ) => switch (member.disposition) {
    AssistanceCheckpointResolvedDisposition(:final disposition) =>
      assistanceVisitLabel(l10n, disposition),
    AssistanceCheckpointDispositionUnresolved() =>
      l10n.eventSuccessAccountabilityUnresolved,
    AssistanceCheckpointDispositionNotProvided() =>
      l10n.eventAssistanceCheckpointVisitUnknown,
    AssistanceCheckpointDispositionUnavailable(:final reason) =>
      reason == AssistanceCheckpointDispositionUnavailableReason.beforeDeparture
          ? l10n.eventAssistanceCheckpointVisitBeforeDeparture
          : l10n.eventAssistanceCheckpointVisitChanged,
  };
}
