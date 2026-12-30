import 'dart:math';

import 'package:catch_host_app/live/assistance/event_assistance_visit_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Original departure members without an arrival observation, including resolved
/// visits. A visit outcome never removes a person from this denominator.
class EventAssistanceCheckpointVisitsSection extends StatefulWidget {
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
  State<EventAssistanceCheckpointVisitsSection> createState() =>
      _EventAssistanceCheckpointVisitsSectionState();
}

class _EventAssistanceCheckpointVisitsSectionState
    extends State<EventAssistanceCheckpointVisitsSection> {
  String _search = '';
  int _page = 0;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unconfirmed = widget.members.where((m) => !m.accountedFor).toList();
    final matches = unconfirmed
        .where(
          (m) =>
              (widget.names[m.attendeeId] ??
                      l10n.eventAssistanceCheckpointUnknownGuest)
                  .toLowerCase()
                  .contains(_search.trim().toLowerCase()),
        )
        .toList();
    final page = min(_page, max(0, (matches.length - 1) ~/ 12));
    return CatchStack(
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              l10n.eventAssistanceCheckpointVisitsTitle,
              variant: CatchTextVariant.titleBar,
            ),
            CatchText(
              l10n.eventAssistanceCheckpointVisitsBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (unconfirmed.length > 12)
          CatchSearchField(
            copy: catchSearchFieldCopy(l10n),
            value: _search,
            placeholder: l10n.eventAssistanceDepartureSearch,
            contractExemption:
                'Local search of original unconfirmed departure members.',
            onChanged: (value) => setState(() {
              _search = value;
              _page = 0;
            }),
          ),
        CatchSection(
          whenEmpty: CatchEmptyReason.noMatch(
            title: l10n.emptyGroupsVisitsTitle,
            clear: CatchEmptyAction(
              label: l10n.emptyChatsSearchWithNoMatchAction,
              onPressed: () => setState(() {
                _search = '';
                _page = 0;
              }),
            ),
          ),
          children: [
            for (final member in matches.skip(page * 12).take(12))
              CatchIndexRow(
                key: ValueKey('checkpoint.visit.${member.attendeeId}'),
                icon: CatchIcons.people,
                title:
                    widget.names[member.attendeeId] ??
                    l10n.eventAssistanceCheckpointUnknownGuest,
                subtitle: widget.names[member.attendeeId] == null
                    ? l10n.eventAssistanceCheckpointUnknownGuestBody
                    : switch (member.disposition) {
                        AssistanceCheckpointResolvedDisposition(
                          :final disposition,
                        ) =>
                          assistanceVisitLabel(l10n, disposition),
                        AssistanceCheckpointDispositionUnresolved() =>
                          l10n.eventSuccessAccountabilityUnresolved,
                        AssistanceCheckpointDispositionNotProvided() =>
                          l10n.eventAssistanceCheckpointVisitUnknown,
                        AssistanceCheckpointDispositionUnavailable(
                          :final reason,
                        ) =>
                          reason ==
                                  AssistanceCheckpointDispositionUnavailableReason
                                      .beforeDeparture
                              ? l10n.eventAssistanceCheckpointVisitBeforeDeparture
                              : l10n.eventAssistanceCheckpointVisitChanged,
                      },
                // A member opens the visit review when the viewer may
                // record one.
                end:
                    widget.onReview != null &&
                        widget.reviewableGuestIds.contains(member.attendeeId)
                    ? const CatchRowEnd.opens()
                    : const CatchRowEnd.none(),
                onTap:
                    widget.onReview != null &&
                        widget.reviewableGuestIds.contains(member.attendeeId)
                    ? () => widget.onReview!(member.attendeeId)
                    : null,
              ),
          ],
        ),
        if (matches.length > 12)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              CatchButton(
                label: l10n.eventAssistanceDeparturePreviousPeople,
                variant: CatchButtonVariant.quiet,
                onPressed: page == 0
                    ? null
                    : () => setState(() => _page = page - 1),
              ),
              CatchButton(
                label: l10n.eventAssistanceDepartureNextPeople,
                variant: CatchButtonVariant.quiet,
                onPressed: (page + 1) * 12 >= matches.length
                    ? null
                    : () => setState(() => _page = page + 1),
              ),
            ],
          ),
      ],
    );
  }
}
