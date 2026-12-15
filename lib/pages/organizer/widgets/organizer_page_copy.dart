import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer_authority.dart';
import 'package:catch_dating_app/pages/event/event_price_copy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';

// The words and facts the organiser page shows, worked out once from the
// organiser and its events, so every section says them the way the
// website's page model does (website/src/features/organizers).

/// Whether the organiser carries the verified seal beside its name.
bool organizerPageVerified(Organizer organizer) =>
    switch (organizer.organizerAuthority.trustState) {
      OrganizerTrustState.ownerVerified ||
      OrganizerTrustState.firstParty => true,
      _ => false,
    };

/// The format the organiser mostly runs: it tints the cover and the dates.
CatchFormat organizerPageFormat(Organizer organizer) =>
    catchFormatForActivity(organizer.hostDefaults.primaryActivityKind);

/// The cover's colour while it loads or when there is no photo yet.
CatchNetworkImageColor organizerPageCoverColor(Organizer organizer) =>
    switch (organizerPageFormat(organizer)) {
      CatchFormat.run => CatchNetworkImageColor.run,
      CatchFormat.dinner => CatchNetworkImageColor.dinner,
      CatchFormat.games => CatchNetworkImageColor.games,
      CatchFormat.courts => CatchNetworkImageColor.courts,
      CatchFormat.nightsOut => CatchNetworkImageColor.nightsOut,
    };

/// Where they are and their handle: "Bandra West, Mumbai · @lanternlane".
String organizerPagePlaceLine(Organizer organizer) {
  final area = organizer.area.trim();
  final city = cityLabel(organizer.location).trim();
  final handle = organizer.instagramHandle?.trim();
  return [
    [
      if (area.isNotEmpty) area,
      if (city.isNotEmpty && city != area) city,
    ].join(', '),
    if (handle != null && handle.isNotEmpty)
      handle.startsWith('@') ? handle : '@$handle',
  ].where((part) => part.isNotEmpty).join(' · ');
}

/// One line of numbers, each shown only when there is data behind it.
String organizerPageStatsLine(Organizer organizer, AppLocalizations l10n) => [
  if (organizer.memberCount > 0)
    l10n.organizerPageFollowers(count: organizer.memberCount),
  if (organizer.reviewCount > 0 && organizer.rating > 0)
    l10n.organizerPageRating(
      rating: organizer.rating.toStringAsFixed(1),
      count: organizer.reviewCount,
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

String? _placeOf(Event event) {
  final place = event.effectiveMeetingLocation?.name.trim();
  return place == null || place.isEmpty ? null : place;
}

/// "Tue 3 Nov, 7:30 PM · Harbour Room": the next event's when and where.
String organizerPageEventWhen(Event event) {
  final start = event.startTime;
  final when =
      '${EventFormatters.shortWeekday(start)} ${start.day} '
      '${EventFormatters.shortMonth(start)}, ${EventFormatters.time(start)}';
  return [when, ?_placeOf(event)].join(' · ');
}

/// "7:30 PM · Harbour Room": a Coming up row's line beside its date tile.
String organizerPageEventDetail(Event event) =>
    [EventFormatters.time(event.startTime), ?_placeOf(event)].join(' · ');

/// "₹499 · 11 places left", or "₹499 · Full".
String organizerPageEventMeta(Event event, AppLocalizations l10n) {
  final places = event.capacityLimit <= 0
      ? null
      : event.isFull
      ? l10n.organizerPageFull
      : l10n.organizerPagePlacesLeft(count: event.spotsRemaining);
  return [eventPriceLabel(l10n, event), ?places].join(' · ');
}

/// The event's button: Book while there is room, otherwise Details.
String organizerPageEventAction(Event event, AppLocalizations l10n) =>
    event.capacityLimit > 0 && event.isFull
    ? l10n.organizerPageDetails
    : l10n.organizerPageBook;
