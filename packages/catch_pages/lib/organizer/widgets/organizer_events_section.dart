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
          CatchEventRow(
            key: ValueKey<String>('club-schedule-event-${event.eventId}'),
            title: event.title,
            date: CatchIndexRowDate(
              day: EventFormatters.shortMonth(event.localStartTime),
              date: '${event.localStartTime.day}',
              format: catchFormatForActivity(event.activityKind),
            ),
            support: [
              organizerPageEventDetail(event, l10n),
              if (event.womenLed && !organizerWomenLed)
                l10n.organizerPageWomenLed,
            ].join(' · '),
            status: event.isFull ? l10n.organizerPageFull : event.priceLabel,
            onTap: select == null ? null : () => select(event),
          ),
      ],
    );
  }
}

/// What it's like: their photos after the cover and past events'. Two across
/// on a phone or in a column as narrow, and four where there is more room.
class OrganizerPhotosSection extends StatelessWidget {
  const OrganizerPhotosSection({super.key, required this.page});

  final OrganizerPage page;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photos = page.moments;
    return CatchSection(
      title: l10n.organizerPageMoments,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchViewport.box(
          builder: (context, box) {
            final perRow = box.sizeClass == CatchWindowSize.compact ? 2 : 4;
            return CatchStack(
              children: [
                for (var start = 0; start < photos.length; start += perRow)
                  CatchStack.gridLine(
                    children: [
                      for (var index = start; index < start + perRow; index++)
                        index < photos.length
                            ? CatchNetworkImage(
                                photos[index].url,
                                aspect: 1,
                                corner: CatchNetworkImageSize.lg,
                                placeholder: organizerPageCoverColor(page),
                                semanticLabel:
                                    photos[index].eventTitle ??
                                    l10n.organizerPageMomentAlt(
                                      name: page.name,
                                      index: photos[index].index!,
                                    ),
                              )
                            : const SizedBox.shrink(),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
