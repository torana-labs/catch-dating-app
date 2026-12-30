import 'package:catch_host_app/live/assistance/event_assistance_visit_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

final class EventAssistanceSweepGuest {
  const EventAssistanceSweepGuest({
    required this.id,
    required this.name,
    required this.disposition,
  });
  final String id, name;
  final AssistanceVisitDisposition disposition;
}

/// The same compact roster opens one guest's visit in live and practice modes.
class EventAssistanceSweepSection extends StatelessWidget {
  const EventAssistanceSweepSection({
    super.key,
    required this.guests,
    required this.onReview,
    this.inGroup = false,
  });
  final List<EventAssistanceSweepGuest> guests;
  final ValueChanged<String>? onReview;

  /// Under a group's own heading, the title steps down to a row title.
  final bool inGroup;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final resolved = guests
        .where((g) => g.disposition != AssistanceVisitDisposition.unresolved)
        .length;
    return CatchStack(
      children: [
        CatchSection(
          title: inGroup ? null : l10n.eventSuccessAccountabilityTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchStack(
              children: [
                if (inGroup)
                  CatchText(
                    l10n.eventSuccessAccountabilityTitle,
                    variant: CatchTextVariant.titleRow,
                  ),
                CatchText(
                  l10n.eventSuccessAccountabilitySubtitle,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                if (guests.isNotEmpty)
                  CatchText(
                    l10n.eventSuccessAccountabilityProgress(
                      resolved: resolved,
                      total: guests.length,
                    ),
                    variant: CatchTextVariant.labelKicker,
                    tone: CatchTextTone.secondary,
                    numeric: true,
                  ),
              ],
            ),
          ],
        ),
        CatchSection(
          whenEmpty: CatchEmptyReason.fillsItself(
            title: l10n.emptyGroupsSweepTitle,
          ),
          children: [
            for (final guest in guests)
              CatchIndexRow(
                key: ValueKey('sweep.guest.${guest.id}'),
                title: guest.name,
                subtitle: assistanceVisitLabel(l10n, guest.disposition),
                marker: switch (guest.disposition) {
                  AssistanceVisitDisposition.returned =>
                    CatchIndexRowTone.success,
                  AssistanceVisitDisposition.departed =>
                    CatchIndexRowTone.neutral,
                  AssistanceVisitDisposition.unresolved =>
                    CatchIndexRowTone.warning,
                },
                onTap: onReview == null ? null : () => onReview!(guest.id),
                end: onReview != null
                    ? const CatchRowEnd.opens()
                    : const CatchRowEnd.none(),
              ),
          ],
        ),
      ],
    );
  }
}
