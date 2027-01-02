import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'write_review_controller.g.dart';

/// **Pattern A: Action controller + static Mutations**
///
/// Most common mutation pattern in the app. [build] returns void — the
/// controller holds no Riverpod state. [Mutation]s ([submitMutation],
/// [deleteMutation]) track the lifecycle of single-shot operations.
/// The UI watches mutations directly via `ref.watch(controller.mutation)`
/// and checks `.isPending`, `.hasError`, `.isSuccess`.
@riverpod
class WriteReviewController extends _$WriteReviewController {
  static final submitMutation = Mutation<void>();
  static final deleteMutation = Mutation<void>();
  static final responseMutation = Mutation<void>();

  final _writes = WritesInTurn<void>();

  @override
  void build() {}

  Future<void> submit({
    required String organizerId,
    required String eventId,
    required String reviewerUserId,
    required String reviewerName,
    required int rating,
    required String comment,
    Review? existingReview,
  }) {
    return _writes.run(
      () => _submit(
        organizerId: organizerId,
        eventId: eventId,
        reviewerUserId: reviewerUserId,
        reviewerName: reviewerName,
        rating: rating,
        comment: comment,
        existingReview: existingReview,
      ),
      action: (eventId, reviewerUserId, rating, comment, existingReview?.id),
    );
  }

  Future<void> _submit({
    required String organizerId,
    required String eventId,
    required String reviewerUserId,
    required String reviewerName,
    required int rating,
    required String comment,
    required Review? existingReview,
  }) async {
    if (rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating', 'Rating must be 1-5.');
    }

    final trimmedComment = comment.trim();
    final repo = ref.read(reviewsRepositoryProvider);
    if (existingReview != null) {
      await repo.updateReview(
        existingReview.copyWith(rating: rating, comment: trimmedComment),
      );
    } else {
      await repo.addReview(
        Review(
          id: '',
          organizerId: organizerId,
          eventId: eventId,
          reviewerUserId: reviewerUserId,
          reviewerName: reviewerName,
          rating: rating,
          comment: trimmedComment,
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  Future<void> delete(String reviewId) {
    return _writes.run(() => _delete(reviewId), action: (reviewId,));
  }

  Future<void> _delete(String reviewId) async {
    if (reviewId.isEmpty) {
      throw ArgumentError.value(reviewId, 'reviewId', 'Review id is required.');
    }
    await ref.read(reviewsRepositoryProvider).deleteReview(reviewId);
  }

  Future<void> setOwnerResponse({
    required String reviewId,
    required String message,
  }) async {
    final trimmedMessage = message.trim();
    if (reviewId.isEmpty) {
      throw ArgumentError.value(reviewId, 'reviewId', 'Review id is required.');
    }
    if (trimmedMessage.isEmpty) {
      throw ArgumentError.value(message, 'message', 'Response is required.');
    }
    await ref
        .read(reviewsRepositoryProvider)
        .setReviewResponse(reviewId: reviewId, message: trimmedMessage);
  }
}
