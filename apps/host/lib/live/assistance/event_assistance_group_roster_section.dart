import 'package:catch_host_app/live/assistance/event_assistance_people_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A guest in the list and, when it is known, how things stand with them.
typedef EventAssistanceGroupGuest = ({String id, String name, String? state});

/// The guests of an event whose group or break can be changed, live and in
/// practice. Tapping one opens them. The wording is the pace groups' unless the
/// caller gives its own.
class EventAssistanceGroupRosterSection extends StatelessWidget {
  const EventAssistanceGroupRosterSection({
    super.key,
    required this.guests,
    required this.onReview,
    this.loading = false,
    this.error,
    this.onReload,
    this.title,
    this.body,
    this.emptyLabel,
  });

  final List<EventAssistanceGroupGuest> guests;
  final ValueChanged<String>? onReview;
  final bool loading;
  final Object? error;
  final VoidCallback? onReload;
  final String? title, body, emptyLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = this.title ?? l10n.eventAssistanceGroupRosterTitle;
    if (loading && guests.isEmpty) {
      return CatchSkeleton.content(
        child: EventAssistanceGroupRosterSection(
          guests: [
            for (final id in const ['1', '2'])
              (
                id: id,
                name: CatchSkeleton.samplePersonName,
                state: CatchSkeleton.sampleContextText,
              ),
          ],
          onReview: (_) {},
          title: title,
          body: body,
        ),
      );
    }
    return EventAssistancePeopleSection(
      title: title,
      about: body ?? l10n.eventAssistanceGroupRosterBody,
      empty: emptyLabel ?? l10n.eventAssistanceGroupNoGuests,
      problem: switch (error) {
        final error? => CatchLocalizedErrorBanner(error, onRetry: onReload),
        null => null,
      },
      people: [
        for (final guest in guests)
          (
            name: guest.name,
            row: CatchPersonRow(
              key: ValueKey('group.guest.${guest.id}'),
              name: guest.name,
              support: guest.state,
              onTap: onReview == null ? null : () => onReview!(guest.id),
            ),
          ),
      ],
    );
  }
}
