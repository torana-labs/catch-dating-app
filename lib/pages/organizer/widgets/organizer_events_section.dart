import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens an event from the organiser page.
typedef OrganizerEventSelectionHandler = void Function(Event event);

/// Coming up: the organiser's events, soonest first, as the board's event
/// rows: the date tile in the format's tint, the time and place, the price
/// with the places left, and Book. With nothing on the calendar it still
/// shows, as the website's does, and says that following is how to hear of
/// the next one.
class OrganizerEventsSection extends StatelessWidget {
  const OrganizerEventsSection({
    super.key,
    required this.organizerName,
    required this.events,
    this.onEventSelected,
  });

  final String organizerName;
  final List<Event> events;
  final OrganizerEventSelectionHandler? onEventSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final select = onEventSelected;
    return CatchSection(
      title: l10n.organizerPageComingUp,
      empty: l10n.organizerPageComingUpEmpty(name: organizerName),
      children: [
        for (final event in events)
          CatchIndexRow(
            key: ValueKey<String>('club-schedule-event-${event.id}'),
            title: event.title,
            density: CatchIndexRowSize.roomy,
            date: CatchIndexRowDate(
              day: EventFormatters.shortWeekday(event.startTime),
              date: '${event.startTime.day}',
              format: catchFormatForActivity(event.activityKind),
            ),
            subtitle: organizerPageEventDetail(event),
            meta: organizerPageEventMeta(event, l10n),
            action: CatchIndexRowAction(
              label: organizerPageEventAction(event, l10n),
              variant: CatchIndexRowActionVariant.primary,
              onPressed: select == null ? null : () => select(event),
            ),
            onTap: select == null ? null : () => select(event),
          ),
      ],
    );
  }
}

/// What it's like: the organiser's photos, two across on a phone and four
/// on a wide page. Nothing when there are none.
class OrganizerMomentsSection extends StatelessWidget {
  const OrganizerMomentsSection({super.key, required this.organizer});

  final Organizer organizer;

  /// The most photos the section shows.
  static const int photoLimit = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photos = organizer.organizerPhotos.take(photoLimit).toList();
    final perRow =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact ? 2 : 4;
    return CatchSection(
      title: l10n.organizerPageMoments,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            for (var start = 0; start < photos.length; start += perRow)
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                equal: true,
                children: [
                  for (var index = start; index < start + perRow; index++)
                    index < photos.length
                        ? CatchNetworkImage(
                            photos[index].thumbnailOrUrl,
                            aspect: 1,
                            corner: CatchNetworkImageSize.lg,
                            placeholder: organizerPageCoverColor(organizer),
                            semanticLabel: l10n.organizerPageMomentAlt(
                              name: organizer.name,
                              index: index + 1,
                            ),
                          )
                        : const SizedBox.shrink(),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
