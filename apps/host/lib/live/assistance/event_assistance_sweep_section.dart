import 'package:catch_host_app/live/assistance/event_assistance_people_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_form.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    this.loading = false,
    this.error,
    this.onReload,
  });
  final List<EventAssistanceSweepGuest> guests;
  final ValueChanged<String>? onReview;
  final bool loading;
  final Object? error;
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final resolved = guests
        .where((g) => g.disposition != AssistanceVisitDisposition.unresolved)
        .length;
    final title = l10n.eventSuccessAccountabilityTitle;
    if (loading && guests.isEmpty) {
      return CatchSkeleton.content(
        child: EventAssistanceSweepSection(
          guests: [
            for (final id in const ['1', '2'])
              EventAssistanceSweepGuest(
                id: id,
                name: CatchSkeleton.samplePersonName,
                disposition: AssistanceVisitDisposition.unresolved,
              ),
          ],
          onReview: (_) {},
        ),
      );
    }
    return EventAssistancePeopleSection(
      title: title,
      note: guests.isEmpty
          ? null
          : l10n.eventSuccessAccountabilityProgress(
              resolved: resolved,
              total: guests.length,
            ),
      about: l10n.eventSuccessAccountabilitySubtitle,
      empty: l10n.eventSuccessAccountabilityEmpty,
      problem: switch (error) {
        final error? => CatchLocalizedErrorBanner(error, onRetry: onReload),
        null => null,
      },
      people: [
        for (final guest in guests)
          (
            name: guest.name,
            row: CatchPersonRow(
              key: ValueKey('sweep.guest.${guest.id}'),
              name: guest.name,
              support: assistanceVisitLabel(l10n, guest.disposition),
              onTap: onReview == null ? null : () => onReview!(guest.id),
            ),
          ),
      ],
    );
  }
}
