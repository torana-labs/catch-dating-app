import 'package:catch_events/events.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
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
    this.area,
    this.instagramHandle,
    this.mainActivity,
    this.logoUrl,
    this.photos = const [],
    this.formats = const [],
    this.upcomingEvents = const [],
    this.reviewSummary = const OrganizerPageReviewSummary(),
    this.latestReviews = const [],
    this.followerCount = 0,
  });

  factory OrganizerPage.fromPage(Map<String, dynamic> data) {
    final identity = Map<String, dynamic>.from(data['identity'] as Map);
    final logo = Map<String, dynamic>.from(identity['logo'] as Map);
    final claim = Map<String, dynamic>.from(data['claim'] as Map);
    return OrganizerPage(
      organizerId: data['organizerId'] as String,
      path: data['path'] as String,
      name: identity['name'] as String,
      description: identity['description'] as String,
      city: identity['city'] as String,
      area: identity['area'] as String?,
      instagramHandle: identity['instagramHandle'] as String?,
      mainActivity: ActivityKind.values.asNameMap()[identity['activityKind']],
      verified: identity['verified'] as bool,
      claim: OrganizerPageClaim.values.byName(claim['state'] as String),
      logoUrl: logo['imageUrl'] as String?,
      photos: [
        for (final photo in _maps(identity['photos']))
          OrganizerPagePhoto(
            url: photo['url'] as String,
            thumbnailUrl: photo['thumbnailUrl'] as String?,
          ),
      ],
      formats: List<String>.unmodifiable(identity['formats'] as List),
      upcomingEvents: [
        for (final event in _maps(data['upcomingEvents']))
          PageEvent.fromPage(event),
      ],
      reviewSummary: OrganizerPageReviewSummary.fromPage(
        Map<String, dynamic>.from(data['reviewSummary'] as Map),
      ),
      latestReviews: [
        for (final review in _maps(data['latestReviews']))
          OrganizerPageReview.fromPage(review),
      ],
      followerCount: data['followerCount'] as int,
    );
  }

  final String organizerId;

  /// The page's own address on the website.
  final String path;
  final String name;
  final String description;
  final String city;
  final String? area;

  /// Without the "@".
  final String? instagramHandle;

  /// What they mostly run; null until they have an event.
  final ActivityKind? mainActivity;
  final bool verified;
  final OrganizerPageClaim claim;
  final String? logoUrl;

  /// The first is the cover.
  final List<OrganizerPagePhoto> photos;
  final List<String> formats;

  /// Soonest first.
  final List<PageEvent> upcomingEvents;
  final OrganizerPageReviewSummary reviewSummary;
  final List<OrganizerPageReview> latestReviews;
  final int followerCount;

  String? get coverUrl => photos.isEmpty ? null : photos.first.url;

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

/// The page's rating. The average counts only people who went; the count and
/// the bars count every published review.
@immutable
class OrganizerPageReviewSummary {
  const OrganizerPageReviewSummary({
    this.rating,
    this.count = 0,
    this.verifiedCount = 0,
    this.byStars = const {},
  });

  factory OrganizerPageReviewSummary.fromPage(Map<String, dynamic> data) {
    final distribution = Map<String, dynamic>.from(data['distribution'] as Map);
    return OrganizerPageReviewSummary(
      rating: (data['rating'] as num?)?.toDouble(),
      count: data['count'] as int,
      verifiedCount: data['verifiedCount'] as int,
      byStars: {
        for (var stars = 5; stars >= 1; stars--)
          stars: distribution['$stars'] as int,
      },
    );
  }

  final double? rating;
  final int count;
  final int verifiedCount;

  /// How many reviews gave each number of stars, five first.
  final Map<int, int> byStars;
}

@immutable
class OrganizerPageReview {
  const OrganizerPageReview({
    required this.id,
    required this.reviewerName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.reply,
  });

  factory OrganizerPageReview.fromPage(Map<String, dynamic> data) {
    final reply = data['ownerResponse'];
    return OrganizerPageReview(
      id: data['id'] as String?,
      reviewerName: data['reviewerName'] as String,
      rating: (data['rating'] as num).round(),
      comment: data['comment'] as String,
      createdAt: DateTime.parse(data['createdAt'] as String),
      reply: reply is Map
          ? OrganizerPageReviewReply(
              hostName: reply['hostName'] as String,
              hostAvatarUrl: reply['hostAvatarUrl'] as String?,
              message: reply['message'] as String,
              updatedAt: DateTime.parse(reply['updatedAt'] as String),
            )
          : null,
    );
  }

  final String? id;
  final String reviewerName;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final OrganizerPageReviewReply? reply;
}

@immutable
class OrganizerPageReviewReply {
  const OrganizerPageReviewReply({
    required this.hostName,
    required this.message,
    required this.updatedAt,
    this.hostAvatarUrl,
  });

  final String hostName;
  final String? hostAvatarUrl;
  final String message;
  final DateTime updatedAt;
}

List<Map<String, dynamic>> _maps(Object? value) => [
  if (value is List)
    for (final item in value) Map<String, dynamic>.from(item as Map),
];
