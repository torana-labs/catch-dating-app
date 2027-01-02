import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/sentence_start.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// How the organizer page words and colors the page record, as the website's
// page view does (website/src/features/organizers/model/organizerPageView.ts). The
// facts themselves come from the record.

/// The format the page takes its color from: what the organizer mostly runs.
CatchFormat organizerPageFormat(OrganizerPage page) =>
    switch (page.mainActivity) {
      final activity? => catchFormatForActivity(activity),
      null => CatchFormat.games,
    };

/// That color as a picture's placeholder, on the
/// cover while it loads or when there is no photo yet.
CatchNetworkImageColor organizerPageCoverColor(OrganizerPage page) =>
    switch (organizerPageFormat(page)) {
      CatchFormat.run => CatchNetworkImageColor.run,
      CatchFormat.dinner => CatchNetworkImageColor.dinner,
      CatchFormat.games => CatchNetworkImageColor.games,
      CatchFormat.courts => CatchNetworkImageColor.courts,
      CatchFormat.nightsOut => CatchNetworkImageColor.nightsOut,
    };

/// "Bandra West, Mumbai", or the city alone.
String organizerPageCityLine(OrganizerPage page) =>
    [?page.area, if (page.city != page.area) page.city].join(', ');

/// What they are and where: "Run club · Bandra West, Mumbai".
String organizerPageKicker(OrganizerPage page) => [
  if (page.category case final category? when category.isNotEmpty) category,
  organizerPageCityLine(page),
].join(' · ');

/// One line of numbers, each shown only when there is data behind it. A
/// number and the word after it never part when the line wraps.
String organizerPageStatsLine(OrganizerPage page, AppLocalizations l10n) {
  final followers = page.followerCount;
  final hosted = page.pastEvents.length;
  return [
        if (page.reviewSummary.rating case final rating?)
          l10n.organizerPageRating(
            rating: rating.toStringAsFixed(1),
            count: page.reviewSummary.verifiedCount,
          ),
        if (followers > 0)
          page.isClaimed
              ? l10n.organizerPageFollowers(count: followers)
              : l10n.organizerPageWaiting(count: followers),
        if (hosted > 0 && page.isClaimed)
          l10n.organizerPageHosted(
            count: hosted,
            shown: hosted < OrganizerPage.pastEventLimit
                ? '$hosted'
                : '$hosted+',
          ),
      ]
      .join(' · ')
      .replaceAllMapped(RegExp(r'(\d\+?) '), (number) => '${number[1]}\u00A0');
}

/// The rows of About: what they do, their own facts, then what their events
/// are usually like, which gives way to what they say themselves.
List<OrganizerPageFact> organizerPageFacts(
  OrganizerPage page,
  AppLocalizations l10n,
) {
  final habits = page.habits;
  final whenSaid = page.facts.any((fact) => fact.label.toLowerCase() == 'when');
  return [
    if (page.formats.isNotEmpty)
      OrganizerPageFact(
        label: l10n.organizerPageFormats,
        value: page.formats.join(', ').sentenceStart,
      ),
    ...[
      ...page.facts,
      if ((habits.weekday, habits.startTime) case (
        final weekday?,
        final start?,
      ) when !whenSaid)
        OrganizerPageFact(
          label: l10n.organizerPageWhen,
          value: l10n.organizerPageWhenMostly(
            day: const [
              'mon',
              'tue',
              'wed',
              'thu',
              'fri',
              'sat',
              'sun',
            ][weekday - 1],
            time: EventFormatters.time(DateTime(2000).add(start)),
          ),
        ),
      if (habits.turnout case final turnout?)
        OrganizerPageFact(
          label: l10n.organizerPageTurnout,
          value: l10n.organizerPageTurnoutAbout(count: turnout),
        ),
      if (_usualPrice(habits, l10n) case final price?)
        OrganizerPageFact(label: l10n.organizerPageUsualPrice, value: price),
    ].take(_factLimit),
  ];
}

const _factLimit = 6;

/// "₹499", "₹299 to ₹799" or "Free to ₹799, most are free".
String? _usualPrice(OrganizerPageHabits habits, AppLocalizations l10n) {
  String label(int rupees) => rupees == 0
      ? l10n.organizerPagePriceFree
      : EventFormatters.priceInPaise(rupees * 100);
  if ((habits.lowestPrice, habits.highestPrice) case (
    final low?,
    final high?,
  )) {
    if (low == high) return label(low);
    final range = l10n.organizerPagePriceRange(
      low: label(low),
      high: label(high),
    );
    return habits.mostlyFree
        ? l10n.organizerPagePriceMostlyFree(price: range)
        : range;
  }
  return null;
}

/// A link's icon: what the address opens, such as a chat or tickets, or its
/// role's. A social page takes the link icon: the row already names it.
IconData organizerPageLinkIcon(OrganizerPageLink link) {
  final host = link.url.host;
  bool at(String names) => RegExp(names).hasMatch(host);
  final byAddress = at(r'whatsapp|wa\.me|telegram|t\.me')
      ? CatchIcons.chat
      : at(r'youtube|youtu\.be|vimeo')
      ? CatchIcons.play
      : at(r'luma|lu\.ma|calendar')
      ? CatchIcons.event
      : at('ticket|insider|district|bookmyshow|allevents|meetup')
      ? CatchIcons.ticket
      : null;
  return switch (link.role) {
    null => byAddress ?? CatchIcons.link,
    OrganizerPageLinkRole.social => byAddress ?? CatchIcons.link,
    OrganizerPageLinkRole.community => CatchIcons.chat,
    OrganizerPageLinkRole.tickets => CatchIcons.ticket,
    OrganizerPageLinkRole.calendar => CatchIcons.event,
    OrganizerPageLinkRole.shop => CatchIcons.pricing,
    OrganizerPageLinkRole.partner => CatchIcons.partner,
    OrganizerPageLinkRole.video => CatchIcons.play,
    OrganizerPageLinkRole.route => CatchIcons.route,
    OrganizerPageLinkRole.website => CatchIcons.web,
    OrganizerPageLinkRole.link => CatchIcons.link,
  };
}

/// "today", "tomorrow", "in 6 days" or "in 3 weeks", as the website counts.
String organizerPageCountdown(
  DateTime start,
  DateTime now,
  AppLocalizations l10n,
) {
  final days = DateTime(
    start.year,
    start.month,
    start.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days <= 0) return l10n.organizerPageCountdownToday;
  if (days == 1) return l10n.organizerPageCountdownTomorrow;
  if (days < 14) return l10n.organizerPageCountdownDays(count: days);
  return l10n.organizerPageCountdownWeeks(count: (days / 7).round());
}

/// "Tue 3 Nov, 7:30 PM · Harbour Room": the next event's when and where.
String organizerPageEventWhen(PageEvent event) {
  final start = event.localStartTime;
  final when =
      '${EventFormatters.shortWeekday(start)} ${start.day} '
      '${EventFormatters.shortMonth(start)}, ${EventFormatters.time(start)}';
  return [when, if (event.place.isNotEmpty) event.place].join(' · ');
}

/// "Sun, 8:00 AM · Harbour Room · on Luma": a row's line beside its date tile.
String organizerPageEventDetail(PageEvent event, AppLocalizations l10n) {
  final day = EventFormatters.shortWeekday(event.localStartTime);
  final time = EventFormatters.time(event.localStartTime);
  return [
    '$day, $time',
    if (event.place.isNotEmpty) event.place,
    if (event.soldBy case final seller?)
      l10n.organizerPageSoldOn(seller: seller.label),
  ].join(' · ');
}

/// "₹499 · 11 places left", "₹499 · Full", or "₹499 · Luma" for an event
/// sold elsewhere.
String organizerPageEventMeta(PageEvent event, AppLocalizations l10n) => [
  event.priceLabel,
  if (event.soldBy case final seller?)
    seller.label
  else if (event.isFull)
    l10n.organizerPageFull
  else if (event.spotsLeft case final spots?)
    l10n.organizerPagePlacesLeft(count: spots),
].join(' · ');

/// The event's button: Book while there is room here, otherwise Details.
String organizerPageEventAction(PageEvent event, AppLocalizations l10n) =>
    event.soldBy != null || event.isFull
    ? l10n.organizerPageDetails
    : l10n.organizerPageBook;
