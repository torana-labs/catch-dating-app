import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens an event from the organizer page.
typedef OrganizerEventSelectionHandler = void Function(PageEvent event);

/// The dates after the next one, a row each: the date tile in the format's
/// color, the day, time and place, and the price or that it is full.
class OrganizerEventsSection extends StatelessWidget {
  const OrganizerEventsSection({
    super.key,
    required this.events,
    this.organizerWomenLed = false,
    this.onEventSelected,
  });

  final List<PageEvent> events;

  /// The page already carries the label, so its rows leave it out.
  final bool organizerWomenLed;
  final OrganizerEventSelectionHandler? onEventSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final select = onEventSelected;
    return CatchSection(
      title: l10n.organizerPageMoreDates,
      children: [
        for (final event in events)
          CatchIndexRow(
            key: ValueKey<String>('club-schedule-event-${event.eventId}'),
            title: event.title,
            titleMaxLines: 2,
            density: CatchIndexRowSize.regular,
            date: CatchIndexRowDate(
              day: EventFormatters.shortMonth(event.localStartTime),
              date: '${event.localStartTime.day}',
              format: catchFormatForActivity(event.activityKind),
            ),
            badge: event.womenLed && !organizerWomenLed
                ? CatchIndexRowBadge(
                    label: l10n.organizerPageWomenLed,
                    tone: CatchBadgeTone.brand,
                  )
                : null,
            subtitle: organizerPageEventDetail(event, l10n),
            end: CatchRowEnd.value(
              event.isFull ? l10n.organizerPageFull : event.priceLabel,
            ),
            onTap: select == null ? null : () => select(event),
          ),
      ],
    );
  }
}

/// What it's like: their photos after the cover, two across on a phone and
/// four on a wide page.
class OrganizerPhotosSection extends StatelessWidget {
  const OrganizerPhotosSection({super.key, required this.page});

  final OrganizerPage page;

  /// The most photos the section shows.
  static const int photoLimit = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photos = page.photos.skip(1).take(photoLimit).toList();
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
                            placeholder: organizerPageCoverColor(page),
                            semanticLabel: l10n.organizerPageMomentAlt(
                              name: page.name,
                              // The cover is photo one.
                              index: index + 2,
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
