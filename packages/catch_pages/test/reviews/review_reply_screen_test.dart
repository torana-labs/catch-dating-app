import 'dart:async';

import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/host_event_review_row.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_pages/reviews/review_reply_screen.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _review = buildReview(
  id: 'supper~guest',
  reviewerName: 'Ishaan Sen',
  rating: 3,
  comment: 'Lovely food, but we waited a long time.',
);

class _Reviews extends Fake implements ReviewsRepository {
  _Reviews(this.review);

  final Review? review;
  final sent = <(String, String)>[];
  Completer<void> answer = Completer<void>();

  @override
  Stream<Review?> watchReview(String reviewId) => Stream.value(review);

  @override
  Future<void> setReviewResponse({
    required String reviewId,
    required String message,
  }) {
    sent.add((reviewId, message));
    return answer.future;
  }
}

Future<void> _open(
  WidgetTester tester,
  _Reviews reviews, {
  MemoryCommandJournalStorage? phone,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        reviewsRepositoryProvider.overrideWithValue(reviews),
        if (phone != null) ...[
          onDeviceStorageProvider.overrideWithValue(() async => phone),
          firebaseAuthProvider.overrideWithValue(
            MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'host-1')),
          ),
        ],
      ],
      child: MaterialApp(
        theme: CatchTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const ReviewReplyScreen(reviewId: 'supper~guest'),
              ),
            ),
            child: const Text('REVIEWS PAGE'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('REVIEWS PAGE'));
  await pumpFeatureUi(tester);
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(ReviewKeys.ownerResponseField),
      matching: find.byType(TextField),
    ),
    text,
  );
  await tester.pump();
}

void main() {
  testWidgets('a reply posts trimmed and closes the screen', (tester) async {
    final reviews = _Reviews(_review);
    await _open(tester, reviews);
    expect(find.text('Lovely food, but we waited a long time.'), findsOne);
    expect(find.text('Anyone who sees your page can read this.'), findsOne);

    // Nothing to post until something is written.
    await tester.tap(find.text('Post reply'));
    await tester.pump();
    expect(reviews.sent, isEmpty);

    await _type(tester, '  Sorry about the wait.  ');
    await tester.tap(find.text('Post reply'));
    await tester.pump();
    expect(reviews.sent, [('supper~guest', 'Sorry about the wait.')]);
    reviews.answer.complete();
    await pumpFeatureUi(tester);
    expect(find.byType(ReviewReplyScreen), findsNothing);
  });

  testWidgets('a reply that does not post says so and stays', (tester) async {
    final reviews = _Reviews(_review);
    await _open(tester, reviews);
    await _type(tester, 'Sorry about the wait.');
    await tester.tap(find.text('Post reply'));
    await tester.pump();
    reviews.answer.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    expect(
      find.text('That didn’t post. Your reply is still here.'),
      findsOneWidget,
    );
    expect(find.text('Sorry about the wait.'), findsOneWidget);
  });

  testWidgets('it takes no words while it posts, and later ones go with the '
      'next try', (tester) async {
    final reviews = _Reviews(_review);
    await _open(tester, reviews);
    await _type(tester, 'Sorry about the wait.');
    await tester.tap(find.text('Post reply'));
    await tester.pump();
    final field = find.byKey(ReviewKeys.ownerResponseField);
    await tester.tapAt(tester.getCenter(field));
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isFalse);
    reviews.answer.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    reviews.answer = Completer<void>()..complete();
    await tester.tap(field);
    await _type(tester, 'Sorry about the wait. Come again.');
    await tester.tap(find.text('Post reply'));
    await pumpFeatureUi(tester);
    expect(reviews.sent, [
      ('supper~guest', 'Sorry about the wait.'),
      ('supper~guest', 'Sorry about the wait. Come again.'),
    ]);
  });

  testWidgets('a reply left half written comes back until it posts', (
    tester,
  ) async {
    final phone = MemoryCommandJournalStorage();
    final reviews = _Reviews(_review)..answer.complete();
    await _open(tester, reviews, phone: phone);
    await _type(tester, 'Sorry about the');
    await _open(tester, reviews, phone: phone);
    expect(find.text('Sorry about the'), findsOneWidget);
    await _type(tester, 'Sorry about the wait.');
    await tester.tap(find.text('Post reply'));
    await pumpFeatureUi(tester);
    expect(reviews.sent, [('supper~guest', 'Sorry about the wait.')]);
    await _open(tester, reviews, phone: phone);
    expect(find.textContaining('Sorry about'), findsNothing);
  });

  testWidgets('a reply already given opens to change it', (tester) async {
    final given = DateTime(2030);
    await _open(
      tester,
      _Reviews(
        _review.copyWith(
          ownerResponse: ReviewOwnerResponse(
            hostUserId: 'host-1',
            hostName: 'Meher',
            message: 'Thank you.',
            createdAt: given,
            updatedAt: given,
          ),
        ),
      ),
    );
    expect(find.text('Thank you.'), findsOneWidget);
    expect(find.text('Save reply'), findsOneWidget);
  });

  testWidgets('a review that was removed says so', (tester) async {
    await _open(tester, _Reviews(null));
    expect(find.text('This review is gone'), findsOneWidget);
    expect(find.text('Post reply'), findsNothing);
  });

  testWidgets('a review row marks a Catch booking and hides an anonymous '
      'name', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CatchRoot(
          child: CatchScreen(
            body: CatchPageBody(
              child: CatchStack(
                children: [
                  HostEventReviewRow(
                    name: 'Rhea K.',
                    rating: 4,
                    comment: 'Great host.',
                    bookedOnCatch: true,
                  ),
                  HostEventReviewRow(
                    name: 'Hidden Name',
                    rating: 5,
                    comment: '',
                    anonymous: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Rhea K.'), findsOneWidget);
    expect(find.text('4 stars'), findsOneWidget);
    expect(find.text('Booked on ${Brand.name}'), findsOneWidget);
    expect(find.text('Hidden Name'), findsNothing);
    expect(find.text('A guest'), findsOneWidget);
  });
}
