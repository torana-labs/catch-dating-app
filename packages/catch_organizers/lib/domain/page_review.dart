import 'package:meta/meta.dart';

/// One published review as a public page record shows it (`publicReview` in
/// `contracts/shared/public_page_common.schema.json`). It never says which
/// account wrote it; a reader's own review comes from their account.
@immutable
class PageReview {
  const PageReview({
    required this.id,
    required this.reviewerName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.verified = false,
    this.reply,
  });

  factory PageReview.fromPage(Map<String, dynamic> data) {
    final reply = data['ownerResponse'];
    return PageReview(
      id: data['id'] as String?,
      reviewerName: data['reviewerName'] as String,
      rating: (data['rating'] as num).round(),
      comment: data['comment'] as String,
      createdAt: DateTime.parse(data['createdAt'] as String),
      verified: data['verificationStatus'] == 'verified',
      reply: reply is Map
          ? PageReviewReply(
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

  /// The reviewer booked the event they write about.
  final bool verified;
  final PageReviewReply? reply;
}

@immutable
class PageReviewReply {
  const PageReviewReply({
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
