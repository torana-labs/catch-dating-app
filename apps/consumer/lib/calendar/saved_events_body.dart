import 'package:catch_consumer_app/calendar/saved_events_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Saved in board order: the next save as a cover card, the rest still to
/// come as a rail of compact cards, the ones gone by after them, then the
/// line on who sees saves.
///
/// Phones scroll each rail sideways; wider windows wrap it into rows and
/// show the next save at the same size as the rest.
class SavedEventsBody extends StatelessWidget {
  const SavedEventsBody({
    super.key,
    required this.state,
    required this.onOpenEvent,
    required this.onFindEvents,
    this.organizerNames = const <String, String>{},
  });

  /// Null while the saves load.
  final SavedEventsListState? state;
  final ValueChanged<GuestEventCard> onOpenEvent;
  final VoidCallback onFindEvents;

  /// Organizer names by id; a missing name leaves the card on its place.
  final Map<String, String> organizerNames;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    final wrap = compact ? CatchRailMode.never : CatchRailMode.always;
    final saves = state;

    if (saves == null) {
      const sample = CatchEventCard(
        variant: CatchEventCardVariant.compact,
        title: CatchSkeleton.sampleDateText,
        format: CatchFormat.games,
        when: CatchSkeleton.sampleTimestampText,
        place: CatchSkeleton.sampleTimestampText,
      );
      return CatchPageBody(
        child: CatchSkeleton.content(
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              const CatchEventCard(
                variant: CatchEventCardVariant.cover,
                title: CatchSkeleton.sampleDateText,
                format: CatchFormat.games,
                when: CatchSkeleton.sampleTimestampText,
                place: CatchSkeleton.sampleTimestampText,
              ),
              CatchRail(
                label: l10n.eventsSavedLater,
                itemWidth: CatchLayout.recommendationRailItemMinWidth,
                wrap: wrap,
                children: const [sample, sample],
              ),
            ],
          ),
        ),
      );
    }

    if (saves.isEmpty) {
      return CatchEmptyState(
        icon: CatchIcons.bookmark,
        title: l10n.eventsSavedEventsScreenTitleNoSavedEventsYet,
        message: l10n.eventsSavedEventsScreenMessageSaveEventsYouWant,
        actions: [
          CatchButton(
            label: l10n.sharedActionFindEvents,
            onPressed: onFindEvents,
          ),
        ],
      );
    }

    // Every save as a card: when, what, who and where, and the price. On a
    // phone the next save is a cover; everything else is compact.
    final next = saves.next;
    final cards = <String, CatchEventCard>{
      for (final event in saves.orderedEvents)
        event.eventId: CatchEventCard(
          key: ValueKey<String>('saved-event-${event.eventId}'),
          variant: compact && event == next
              ? CatchEventCardVariant.cover
              : CatchEventCardVariant.compact,
          title: event.title,
          format: catchFormatForActivity(event.activityKind),
          formatLabel: event.eventFormat.label,
          when:
              '${EventFormatters.shortWeekday(event.localStartTime)} '
              '${event.localStartTime.day} '
              '${EventFormatters.shortMonth(event.localStartTime)} · '
              '${EventFormatters.time(event.localStartTime)}',
          place: [
            ?organizerNames[event.organizerId],
            if (event.locationName.isNotEmpty) event.locationName,
          ].join(' · '),
          // What a night that is over cost no longer helps anyone.
          price: event.startTime.isBefore(saves.now)
              ? null
              : _price(l10n, event),
          flag: event.isCancelled ? l10n.eventsSavedCancelled : null,
          status: event.isCancelled
              ? CatchEventCardStatus.cancelled
              : event.startTime.isBefore(saves.now)
              ? CatchEventCardStatus.past
              : null,
          onTap: () => onOpenEvent(event),
        ),
    };

    final later = saves.later;
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          if (next != null)
            CatchSection(
              key: const ValueKey<String>('saved-next'),
              title: l10n.eventsSavedNext,
              dividers: CatchSectionPlacement.none,
              children: [
                if (compact)
                  cards[next.eventId]!
                else
                  CatchRail(
                    label: l10n.eventsSavedNext,
                    itemWidth: CatchLayout.recommendationRailItemMinWidth,
                    wrap: wrap,
                    children: [cards[next.eventId]!],
                  ),
              ],
            ),
          if (later.isNotEmpty)
            CatchSection(
              key: const ValueKey<String>('saved-later'),
              title: l10n.eventsSavedLater,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchRail(
                  label: l10n.eventsSavedLater,
                  itemWidth: CatchLayout.recommendationRailItemMinWidth,
                  wrap: wrap,
                  children: [for (final event in later) cards[event.eventId]!],
                ),
              ],
            ),
          if (saves.past.isNotEmpty)
            CatchSection(
              key: const ValueKey<String>('saved-gone-by'),
              title: l10n.eventsSavedGoneBy,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchRail(
                  label: l10n.eventsSavedGoneBy,
                  itemWidth: CatchLayout.recommendationRailItemMinWidth,
                  wrap: wrap,
                  children: [
                    for (final event in saves.past) cards[event.eventId]!,
                  ],
                ),
              ],
            ),
          // With nothing left to come, the page still leads somewhere.
          if (next == null)
            CatchButton(
              label: l10n.sharedActionFindEvents,
              fullWidth: true,
              onPressed: onFindEvents,
            ),
          CatchText(
            l10n.eventsSavedPrivate,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
    );
  }
}

String? _price(AppLocalizations l10n, GuestEventCard event) {
  if (event.priceHiddenForGuests) return null;
  final paise = event.priceInPaise;
  if (paise == null || paise == 0) return l10n.eventsSavedFree;
  final currency = event.currency;
  final price = currency == null
      ? EventFormatters.priceInPaise(paise)
      : EventFormatters.priceInPaise(paise, currencyCode: currency);
  return event.demandPricing
      ? l10n.eventsEventPriceCopyFromPrice(price: price)
      : price;
}
