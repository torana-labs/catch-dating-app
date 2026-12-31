import 'dart:math' as math;

import 'package:catch_events/events.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_organizers/domain/page_review.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:meta/meta.dart';

/// How far an organizer's page has got from a public listing to its own.
enum OrganizerPageClaim { unclaimed, claimPending, claimed, verified }

/// An organizer's public page, as the server builds it for the website and
/// the apps alike (`organizerPublicPage/{organizerId}`,
/// `contracts/firestore/organizer_public_pages.schema.json`). A draft's page
/// comes from the same builder, through the team's preview.
///
/// Everything a guest reads on the page is already decided here: who is
/// verified, what they mostly run, which events and reviews count. What
/// depends on the reader, such as following or messaging a host, is not.
@immutable
class OrganizerPage {
  const OrganizerPage({
    required this.organizerId,
    required this.path,
    required this.name,
    required this.description,
    required this.city,
    required this.verified,
    required this.claim,
    this.claimable = false,
    this.ownerMade = false,
    this.womenLed = false,
    this.category,
    this.headline,
    this.area,
    this.instagramHandle,
    this.mainActivity,
    this.logoUrl,
    this.photos = const [],
    this.formats = const [],
    this.facts = const [],
    this.links = const [],
    this.notes = const [],
    this.upcomingEvents = const [],
    this.pastEvents = const [],
    this.reviewSummary = const OrganizerPageReviewSummary(),
    this.latestReviews = const [],
    this.followerCount = 0,
  });

  factory OrganizerPage.fromPage(Map<String, dynamic> data) {
    final identity = Map<String, dynamic>.from(data['identity'] as Map);
    final logo = Map<String, dynamic>.from(identity['logo'] as Map);
    final claim = Map<String, dynamic>.from(data['claim'] as Map);
    final listing = Map<String, dynamic>.from(data['listing'] as Map);
    final reviews = OrganizerPageReviewSummary.fromPage(
      Map<String, dynamic>.from(data['reviewSummary'] as Map),
    );
    final facts = [
      for (final fact in _maps(listing['facts']))
        OrganizerPageFact(
          label: (fact['label'] as String).trim(),
          value: (fact['value'] as String).trim(),
        ),
    ];
    return OrganizerPage(
      organizerId: data['organizerId'] as String,
      path: data['path'] as String,
      name: identity['name'] as String,
      description: identity['description'] as String,
      city: identity['city'] as String,
      category: identity['category'] as String?,
      headline: _ownLine(
        identity['headline'],
        name: identity['name'] as String,
      ),
      area: identity['area'] as String?,
      instagramHandle: identity['instagramHandle'] as String?,
      mainActivity: ActivityKind.values.asNameMap()[identity['activityKind']],
      verified: identity['verified'] as bool,
      claim: OrganizerPageClaim.values.byName(claim['state'] as String),
      claimable: claim['claimable'] as bool,
      ownerMade: listing['listingVariant'] == 'appCreatedOrganizer',
      womenLed: data['womenLed'] == true,
      logoUrl: logo['imageUrl'] as String?,
      photos: [
        for (final photo in _maps(identity['photos']))
          OrganizerPagePhoto(
            url: photo['url'] as String,
            thumbnailUrl: photo['thumbnailUrl'] as String?,
          ),
      ],
      formats: List<String>.unmodifiable(identity['formats'] as List),
      facts: [
        for (final fact in facts)
          if (fact.isForGuests(reviewsReadable: reviews.readable)) fact,
      ],
      links: switch (_maps(data['links'])) {
        [] => _sourceLinks(_maps(listing['sources'])),
        final own => [for (final link in own) OrganizerPageLink.fromPage(link)],
      },
      notes: [
        for (final note in _maps(data['notes'])) OrganizerNote.fromJson(note),
      ],
      upcomingEvents: [
        for (final event in _maps(data['upcomingEvents']))
          PageEvent.fromPage(event),
      ],
      pastEvents: [
        for (final event in _maps(data['pastMoments']))
          PageEvent.fromPage(event),
      ],
      reviewSummary: reviews,
      latestReviews: [
        for (final review in _maps(data['latestReviews']))
          PageReview.fromPage(review),
      ],
      followerCount: data['followerCount'] as int,
    );
  }

  final String organizerId;

  /// The page's own address on the website.
  final String path;
  final String name;

  /// Their own words, in About.
  final String description;

  /// What they are: "Run club".
  final String? category;

  /// One line about them, under the name; null when it only repeats the name.
  final String? headline;
  final String city;
  final String? area;

  /// Without the "@".
  final String? instagramHandle;

  /// What they mostly run; null until they have an event.
  final ActivityKind? mainActivity;
  final bool verified;

  /// Run by women, as they told us.
  final bool womenLed;
  final OrganizerPageClaim claim;

  /// Whoever runs an unclaimed page may ask for it now.
  final bool claimable;

  /// The organizer made this page in the Host app, so there is nothing to
  /// claim.
  final bool ownerMade;
  final String? logoUrl;

  /// The first is the cover.
  final List<OrganizerPagePhoto> photos;
  final List<String> formats;

  /// What else a guest should know: "Where we meet", "Who it suits".
  final List<OrganizerPageFact> facts;

  /// The links they chose; until they choose any, the public pages the
  /// listing came from.
  final List<OrganizerPageLink> links;

  /// Short lines from the team: the pinned one, then the newest.
  final List<OrganizerNote> notes;

  /// Soonest first.
  final List<PageEvent> upcomingEvents;

  /// Most recent first, at most [pastEventLimit].
  final List<PageEvent> pastEvents;
  final OrganizerPageReviewSummary reviewSummary;
  final List<PageReview> latestReviews;
  final int followerCount;

  /// This page with other words on it, as the Host app's editor shows it
  /// before they are saved.
  OrganizerPage withWords({
    required String name,
    required String description,
    required String city,
    required String? area,
    required String? category,
    required String? instagramHandle,
    required bool womenLed,
  }) => OrganizerPage(
    organizerId: organizerId,
    path: path,
    name: name,
    description: description,
    city: city,
    verified: verified,
    claim: claim,
    claimable: claimable,
    ownerMade: ownerMade,
    womenLed: womenLed,
    category: category,
    headline: headline,
    area: area,
    instagramHandle: instagramHandle,
    mainActivity: mainActivity,
    logoUrl: logoUrl,
    photos: photos,
    formats: formats,
    facts: facts,
    links: links,
    notes: notes,
    upcomingEvents: upcomingEvents,
    pastEvents: pastEvents,
    reviewSummary: reviewSummary,
    latestReviews: latestReviews,
    followerCount: followerCount,
  );

  /// The record keeps this many ended events.
  static const int pastEventLimit = 24;

  /// Their first photo, or an event's until they add one.
  String? get coverUrl =>
      photos.firstOrNull?.url ??
      [
        for (final event in upcomingEvents.followedBy(pastEvents))
          if (event.soldBy == null) ?event.photoUrl,
      ].firstOrNull;

  /// What their events look like: every photo of theirs after the cover, then
  /// past events' to fill a row. A page built from public pages shows none,
  /// and no photo shows twice. The website has the same rule (`photosOf` in
  /// `organizerPageView.ts`).
  List<OrganizerPageMoment> get moments {
    if (!isClaimed) return const [];
    final shown = {?coverUrl, for (final photo in photos) photo.url};
    final own = [
      for (final (index, photo) in photos.indexed.skip(1))
        // The cover is photo one.
        OrganizerPageMoment(url: photo.thumbnailOrUrl, index: index + 1),
    ];
    final all = [
      ...own,
      for (final event in pastEvents)
        if (event.photoUrl case final url?
            when event.soldBy == null && shown.add(url))
          OrganizerPageMoment(url: url, eventTitle: event.title),
    ].take(math.max(momentLimit, own.length)).toList();
    final fillsUnevenly =
        all.length > own.length && all.length > 2 && all.length.isOdd;
    return fillsUnevenly ? all.sublist(0, all.length - 1) : all;
  }

  /// The most photos [moments] fills up to.
  static const int momentLimit = 8;

  /// The page is the organizer's own, not one built from public pages.
  bool get isClaimed =>
      verified ||
      ownerMade ||
      claim == OrganizerPageClaim.claimed ||
      claim == OrganizerPageClaim.verified;

  /// Where whoever runs it asks for the page, on the website; null when it
  /// cannot be claimed now.
  String? get claimPath =>
      !isClaimed && claimable && claim == OrganizerPageClaim.unclaimed
      ? Uri(
          path: '/claim/',
          queryParameters: {'listing': organizerId},
        ).toString()
      : null;

  /// Where anyone asks for a correction or a removal, on the website.
  String get reportPath => Uri(
    path: '/listings/request/',
    queryParameters: {'organizer': organizerId},
  ).toString();

  /// The links to show at [now]: a page built this morning may hold one that
  /// has ended since.
  List<OrganizerPageLink> linksAt(DateTime now) {
    final live = [
      for (final link in links)
        if (!(link.showUntil?.isBefore(now) ?? false)) link,
    ];
    return [
      ...live.where((link) => link.pinned),
      ...live.where((link) => !link.pinned),
    ];
  }

  /// What their events are usually like, worked out from the events here.
  OrganizerPageHabits get habits =>
      OrganizerPageHabits.of(upcoming: upcomingEvents, past: pastEvents);

  /// The events still to come at [now], soonest first.
  List<PageEvent> comingUpAt(DateTime now) => [
    for (final event in upcomingEvents)
      if (event.isComingUpAt(now)) event,
  ];
}

@immutable
class OrganizerPagePhoto {
  const OrganizerPagePhoto({required this.url, this.thumbnailUrl});

  final String url;
  final String? thumbnailUrl;

  String get thumbnailOrUrl => thumbnailUrl ?? url;
}

/// One photo of what their events are like: theirs, or a past event's.
@immutable
class OrganizerPageMoment {
  const OrganizerPageMoment({required this.url, this.index, this.eventTitle});

  final String url;

  /// Which of their photos it is, from one; null for an event's.
  final int? index;
  final String? eventTitle;
}

/// A labelled fact about the organizer.
@immutable
class OrganizerPageFact {
  const OrganizerPageFact({required this.label, required this.value});

  final String label;
  final String value;

  /// Notes from the listing's intake, and what the page says elsewhere: the
  /// place is over the name and Instagram is among the links.
  static const _notShown = {
    'claim state',
    'indexing',
    'city evidence',
    'location target',
    'location',
    'instagram',
  };

  bool isForGuests({required bool reviewsReadable}) =>
      !_notShown.contains(label.toLowerCase()) &&
      (reviewsReadable ||
          !RegExp(
            'rating|review',
            caseSensitive: false,
          ).hasMatch('$label $value'));
}

/// What an owner's link is for, which picks its icon.
enum OrganizerPageLinkRole {
  community,
  social,
  tickets,
  calendar,
  shop,
  partner,
  video,
  route,
  website,
  link,
}

/// A link the organizer put on their page.
@immutable
class OrganizerPageLink {
  const OrganizerPageLink({
    required this.id,
    required this.label,
    required this.url,
    this.subtitle,
    this.role,
    this.pinned = false,
    this.showUntil,
  });

  factory OrganizerPageLink.fromPage(Map<String, dynamic> data) =>
      OrganizerPageLink(
        id: data['id'] as String,
        label: data['label'] as String,
        subtitle: data['subtitle'] as String?,
        url: Uri.parse(data['url'] as String),
        role: OrganizerPageLinkRole.values.asNameMap()[data['icon']],
        pinned: data['pinned'] as bool,
        showUntil: _instant(data['showUntil']),
      );

  final String id;
  final String label;
  final String? subtitle;
  final Uri url;

  /// Null when they did not say; the address then says it.
  final OrganizerPageLinkRole? role;
  final bool pinned;

  /// Hidden after this; null for a link that stays.
  final DateTime? showUntil;

  /// "chat.whatsapp.com/lantern-lane", for a link without its own line.
  String get address {
    final host = url.host.replaceFirst('www.', '');
    final path = url.path.replaceFirst(RegExp(r'/+$'), '');
    return path.length > 1 && path.length < 32 ? '$host$path' : host;
  }
}

/// The public pages a listing was built from, for a page with no links of its
/// own. How it was seeded is not a page a guest can open.
List<OrganizerPageLink> _sourceLinks(List<Map<String, dynamic>> sources) {
  const notPages = {'user_supplied', 'embedded_event_data', 'catch_demo'};
  final seen = <String>{};
  return [
    for (final source in sources)
      if (source['href'] case final String href
          when href.startsWith('https://') &&
              !notPages.contains(source['type']) &&
              seen.add(href))
        OrganizerPageLink(
          id: href,
          label: source['label'] as String,
          url: Uri.parse(href),
        ),
  ];
}

/// What an organizer's events are usually like, as the website works it out
/// (`usualFacts` in website/src/features/organizers/model/organizerPageView.ts).
/// Each part is null until enough events say it.
@immutable
class OrganizerPageHabits {
  const OrganizerPageHabits({
    this.weekday,
    this.startTime,
    this.turnout,
    this.lowestPrice,
    this.highestPrice,
    this.mostlyFree = false,
  });

  factory OrganizerPageHabits.of({
    required List<PageEvent> upcoming,
    required List<PageEvent> past,
  }) {
    final all = [...upcoming, ...past];
    final starts = [for (final event in all) event.localStartTime];
    final came = [
      for (final event in past)
        if (event.cameCount case final count? when count > 0) count,
    ];
    final prices = [for (final event in all) ?_rupees(event.priceLabel)];
    return OrganizerPageHabits(
      weekday: all.length < 2
          ? null
          : _mostCommon([for (final start in starts) start.weekday]),
      startTime: all.length < 2
          ? null
          : _mostCommon([
              for (final start in starts)
                Duration(hours: start.hour, minutes: start.minute),
            ]),
      turnout: came.isEmpty
          ? null
          : (came.reduce((a, b) => a + b) / came.length).round(),
      lowestPrice: prices.length < 2 ? null : prices.reduce(math.min),
      highestPrice: prices.length < 2 ? null : prices.reduce(math.max),
      mostlyFree:
          prices.where((price) => price == 0).length * 2 > prices.length,
    );
  }

  /// [DateTime.monday] to [DateTime.sunday].
  final int? weekday;

  /// Since midnight on the event's own clock.
  final Duration? startTime;

  /// How many come to an event that counted them.
  final int? turnout;
  final int? lowestPrice;
  final int? highestPrice;
  final bool mostlyFree;
}

/// The amount in "₹499", 0 for "Free", null for a price not out yet.
int? _rupees(String label) {
  if (label.trim().toLowerCase() == 'free') return 0;
  final amount = RegExp(r'₹\s*([\d,]+)').firstMatch(label)?.group(1);
  return amount == null ? null : int.tryParse(amount.replaceAll(',', ''));
}

/// The first of the most frequent [values].
T? _mostCommon<T>(List<T> values) {
  final counts = <T, int>{};
  for (final value in values) {
    counts[value] = (counts[value] ?? 0) + 1;
  }
  T? best;
  for (final MapEntry(:key, :value) in counts.entries) {
    if (best == null || value > counts[best]!) best = key;
  }
  return best;
}

/// The page's rating. The average counts only people who went; the count
/// takes every published review.
@immutable
class OrganizerPageReviewSummary {
  const OrganizerPageReviewSummary({
    this.rating,
    this.count = 0,
    this.verifiedCount = 0,
    this.readable = true,
  });

  factory OrganizerPageReviewSummary.fromPage(Map<String, dynamic> data) =>
      OrganizerPageReviewSummary(
        rating: (data['rating'] as num?)?.toDouble(),
        count: data['count'] as int,
        verifiedCount: data['verifiedCount'] as int,
        readable: data['readState'] == 'enabled',
      );

  final double? rating;
  final int count;
  final int verifiedCount;

  /// The page may show reviews.
  final bool readable;
}

/// A headline that says more than the heading over it. One written for a
/// listing found on public pages is `<name> in <city>`, which says nothing new.
String? _ownLine(Object? headline, {required String name}) =>
    switch (headline) {
      final String line
          when line.trim().isNotEmpty &&
              !line.toLowerCase().contains(name.trim().toLowerCase()) =>
        line.trim(),
      _ => null,
    };

/// A record's timestamp: Firestore's own from the published page, its parts
/// from the team's preview.
DateTime? _instant(Object? value) => nullableDateTimeFromFirestoreValue(value);

List<Map<String, dynamic>> _maps(Object? value) => [
  if (value is List)
    for (final item in value) Map<String, dynamic>.from(item as Map),
];
