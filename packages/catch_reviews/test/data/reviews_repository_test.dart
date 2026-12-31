import 'package:catch_account/account.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class TestFirebaseFunctions extends Fake implements FirebaseFunctions {
  final callables = <String, TestHttpsCallable>{};

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    return callables.putIfAbsent(name, () => TestHttpsCallable(name));
  }
}

class TestHttpsCallable extends Fake implements HttpsCallable {
  TestHttpsCallable(this.name);

  final String name;
  final calls = <Object?>[];

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    calls.add(parameters);
    return TestHttpsCallableResult<T>(null as T);
  }
}

class TestHttpsCallableResult<T> extends Fake
    implements HttpsCallableResult<T> {
  TestHttpsCallableResult(this.dataValue);

  final T dataValue;

  @override
  T get data => dataValue;
}

void main() {
  group('ReviewsRepository', () {
    late FakeFirebaseFirestore firestore;
    late TestFirebaseFunctions functions;
    late ReviewsRepository repository;

    setUp(() {
      firestore = FakeFirebaseFirestore();
      functions = TestFirebaseFunctions();
      repository = ReviewsRepository(firestore, functions);
    });

    test('reviewIdForEventUser is deterministic and path-safe', () {
      expect(
        ReviewsRepository.reviewIdForEventUser(
          eventId: 'event-1',
          reviewerUserId: 'runner-1',
        ),
        'event-1~runner-1',
      );

      expect(
        () => ReviewsRepository.reviewIdForEventUser(
          eventId: '',
          reviewerUserId: 'runner-1',
        ),
        throwsArgumentError,
      );
      expect(
        () => ReviewsRepository.reviewIdForEventUser(
          eventId: 'event-1',
          reviewerUserId: 'runner/1',
        ),
        throwsArgumentError,
      );
    });

    test(
      'addReview delegates deterministic event reviews to callable',
      () async {
        final review = _review();

        await repository.addReview(review);

        final callable =
            functions.httpsCallable('createEventReview') as TestHttpsCallable;
        expect(callable.calls, [
          {
            'organizerId': 'club-1',
            'eventId': 'event-1',
            'rating': 5,
            'comment': 'Great event.',
          },
        ]);
      },
    );

    test('updateReview and deleteReview delegate to callables', () async {
      await repository.updateReview(
        _review().copyWith(id: 'event-1~runner-1', rating: 4),
      );
      await repository.deleteReview('event-1~runner-1');

      final updateCallable =
          functions.httpsCallable('updateEventReview') as TestHttpsCallable;
      final deleteCallable =
          functions.httpsCallable('deleteEventReview') as TestHttpsCallable;
      expect(updateCallable.calls, [
        {
          'reviewId': 'event-1~runner-1',
          'rating': 4,
          'comment': 'Great event.',
        },
      ]);
      expect(deleteCallable.calls, [
        {'reviewId': 'event-1~runner-1'},
      ]);
    });

    test('setReviewResponse delegates host responses to callable', () async {
      await repository.setReviewResponse(
        reviewId: 'event-1~runner-1',
        message: 'Thanks for joining us.',
      );

      final callable =
          functions.httpsCallable('setReviewResponse') as TestHttpsCallable;
      expect(callable.calls, [
        {'reviewId': 'event-1~runner-1', 'message': 'Thanks for joining us.'},
      ]);
    });

    test(
      'organizer and event review lists read only published reviews',
      () async {
        await _seedModeratedReviews(firestore);

        await expectLater(
          repository.watchReviewsForEvent('event-1'),
          emits([isA<Review>().having((r) => r.id, 'id', 'event-1~runner-1')]),
        );
      },
    );

    test('an organizer reads their own published reviews, newest first, and '
        'one review by its id', () async {
      await _seedModeratedReviews(firestore);
      final older = firestore.collection('reviews').doc('event-2~runner-9');
      await older.set({
        'organizerId': 'club-1',
        'eventId': 'event-2',
        'reviewerName': 'Guest',
        'rating': 4,
        'comment': 'Good fun.',
        'moderationStatus': 'published',
        'createdAt': DateTime.utc(2026, 4),
      });
      await firestore.collection('reviews').doc('other').set({
        'organizerId': 'club-2',
        'reviewerName': 'Guest',
        'rating': 4,
        'comment': 'Another organizer.',
        'moderationStatus': 'published',
        'createdAt': DateTime.utc(2026, 6),
      });

      final reviews = await repository.watchReviewsForOrganizer('club-1').first;
      expect(reviews.map((review) => review.id), [
        'event-1~runner-1',
        'event-2~runner-9',
      ]);
      expect(
        (await repository.watchReview('event-2~runner-9').first)?.comment,
        'Good fun.',
      );
      expect(await repository.watchReview('missing').first, isNull);
    });

    test('reviewer lists keep the author\'s pending reviews', () async {
      await _seedModeratedReviews(firestore);

      await expectLater(
        repository.watchReviewsByUser('runner-2'),
        emits([
          isA<Review>()
              .having((r) => r.id, 'id', 'event-1~runner-2')
              .having((r) => r.moderationStatus, 'status', 'pending'),
        ]),
      );
    });

    test(
      'the event list adds the signed-in author\'s own hidden review',
      () async {
        await _seedModeratedReviews(firestore);
        final container = ProviderContainer(
          overrides: [
            reviewsRepositoryProvider.overrideWithValue(repository),
            uidProvider.overrideWith((ref) => Stream.value('runner-2')),
          ],
        );
        addTearDown(container.dispose);
        final provider = watchReviewsForEventProvider('event-1');
        final subscription = container.listen(provider, (_, _) {});
        addTearDown(subscription.close);
        await container.read(uidProvider.future);

        final reviews = await container.read(provider.future);

        expect(reviews.map((r) => r.id).toSet(), {
          'event-1~runner-1',
          'event-1~runner-2',
        });
      },
    );

    test('withOwnEventReview keeps one copy, newest first', () {
      final older = _review().copyWith(
        id: 'event-1~runner-1',
        createdAt: DateTime.utc(2026, 5),
      );
      final newer = _review(
        reviewerUserId: 'runner-2',
      ).copyWith(id: 'event-1~runner-2', createdAt: DateTime.utc(2026, 6));

      expect(withOwnEventReview([older], null), [older]);
      expect(withOwnEventReview([older], older), [older]);
      expect(withOwnEventReview([older], newer), [newer, older]);
    });

    test(
      'watchUserReviewForEvent emits the deterministic review doc',
      () async {
        await firestore.collection('reviews').doc('event-1~runner-1').set({
          'organizerId': 'club-1',
          'eventId': 'event-1',
          'reviewerUserId': 'runner-1',
          'reviewerName': 'Runner One',
          'rating': 5,
          'comment': 'Great event.',
          'createdAt': DateTime.utc(2026, 5),
        });

        await expectLater(
          repository.watchUserReviewForEvent(
            eventId: 'event-1',
            reviewerUserId: 'runner-1',
          ),
          emits(
            isA<Review>()
                .having((r) => r.id, 'id', 'event-1~runner-1')
                .having((r) => r.eventId, 'eventId', 'event-1')
                .having((r) => r.reviewerUserId, 'reviewerUserId', 'runner-1'),
          ),
        );
      },
    );

    test(
      'watchUserReviewForEvent emits null when the deterministic doc is absent',
      () async {
        await expectLater(
          repository.watchUserReviewForEvent(
            eventId: 'event-missing',
            reviewerUserId: 'runner-1',
          ),
          emits(isNull),
        );
      },
    );

    test('addReview rejects reviews without a eventId', () async {
      expect(
        () => repository.addReview(_review(eventId: null)),
        throwsArgumentError,
      );
    });
  });
}

/// One published, one pending, one rejected and one unmoderated review of the
/// same event, each by a different guest.
Future<void> _seedModeratedReviews(FakeFirebaseFirestore firestore) async {
  const statuses = <String, String?>{
    'runner-1': 'published',
    'runner-2': 'pending',
    'runner-3': 'rejected',
    'runner-4': null,
  };
  for (final MapEntry(key: uid, value: status) in statuses.entries) {
    await firestore.collection('reviews').doc('event-1~$uid').set({
      'organizerId': 'club-1',
      'eventId': 'event-1',
      'reviewerUserId': uid,
      'reviewerName': 'Guest $uid',
      'rating': 5,
      'comment': 'Great event.',
      'moderationStatus': ?status,
      'createdAt': DateTime.utc(2026, 5),
    });
  }
}

Review _review({
  String organizerId = 'club-1',
  String? eventId = 'event-1',
  String reviewerUserId = 'runner-1',
}) {
  return Review(
    id: '',
    organizerId: organizerId,
    eventId: eventId,
    reviewerUserId: reviewerUserId,
    reviewerName: 'Runner One',
    rating: 5,
    comment: 'Great event.',
    createdAt: DateTime.utc(2026, 5),
  );
}
