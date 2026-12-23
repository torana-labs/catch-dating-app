import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';

// How the organiser page words and colours the page record, as the website's
// page view does (website/src/features/organizers/organizerPageView.ts). The
// facts themselves come from the record.

/// The colour the page takes from what the organiser mostly runs, on the
/// cover while it loads or when there is no photo yet.
CatchNetworkImageColor organizerPageCoverColor(OrganizerPage page) =>
    switch (page.mainActivity) {
      final activity? => switch (catchFormatForActivity(activity)) {
        CatchFormat.run => CatchNetworkImageColor.run,
        CatchFormat.dinner => CatchNetworkImageColor.dinner,
        CatchFormat.games => CatchNetworkImageColor.games,
        CatchFormat.courts => CatchNetworkImageColor.courts,
        CatchFormat.nightsOut => CatchNetworkImageColor.nightsOut,
      },
      null => CatchNetworkImageColor.games,
    };

/// How far a page without the verified seal has got, as its badge says it.
OrganizerTrustState organizerPageTrust(OrganizerPageClaim claim) =>
    switch (claim) {
      OrganizerPageClaim.unclaimed => OrganizerTrustState.crawledUnclaimed,
      OrganizerPageClaim.claimPending => OrganizerTrustState.claimPending,
      OrganizerPageClaim.claimed => OrganizerTrustState.claimedUnverified,
      OrganizerPageClaim.verified => OrganizerTrustState.ownerVerified,
    };

/// "Bandra West, Mumbai", or the city alone.
String organizerPageCityLine(OrganizerPage page) =>
    [?page.area, if (page.city != page.area) page.city].join(', ');

/// Where they are and their handle: "Bandra West, Mumbai · @lanternlane".
String organizerPagePlaceLine(OrganizerPage page) => [
  organizerPageCityLine(page),
  if (page.instagramHandle case final handle?) '@$handle',
].join(' · ');

/// One line of numbers, each shown only when there is data behind it.
String organizerPageStatsLine(OrganizerPage page, AppLocalizations l10n) => [
  if (page.followerCount > 0)
    l10n.organizerPageFollowers(count: page.followerCount),
  if (page.reviewSummary.rating case final rating?)
    l10n.organizerPageRating(
      rating: rating.toStringAsFixed(1),
      count: page.reviewSummary.verifiedCount,
    ),
].join(' · ');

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

/// "7:30 PM · Harbour Room": a Coming up row's line beside its date tile.
String organizerPageEventDetail(PageEvent event) => [
  EventFormatters.time(event.localStartTime),
  if (event.place.isNotEmpty) event.place,
].join(' · ');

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
