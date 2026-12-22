import 'package:catch_organizers/data/organizer_posts_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late OrganizerPostsRepository repository;

  Future<void> addPost(
    String id, {
    String organizerId = 'org-1',
    String status = 'active',
    Object? text = 'Doors open at 7:30.',
    int day = 1,
  }) => firestore.doc('organizers/$organizerId/posts/$id').set({
    'status': status,
    'text': ?text,
    'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, day)),
  });

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = OrganizerPostsRepository(firestore, _Functions());
  });

  test(
    "a follower update's words are read by post id, for one organizer",
    () async {
      await addPost('post-1', text: 'New dates are up.');
      await addPost('post-2', day: 2);
      await addPost('other', organizerId: 'org-2', text: 'Not yours.');

      expect(await repository.watchPostTexts('org-1').first, {
        'post-2': 'Doors open at 7:30.',
        'post-1': 'New dates are up.',
      });
    },
  );

  test('a removed update, or one without words, is left out', () async {
    await addPost('removed', status: 'removed');
    await addPost('photo-only', text: null);
    await addPost('not-words', text: 7);

    expect(await repository.watchPostTexts('org-1').first, isEmpty);
  });

  test('new words arrive as they are posted', () async {
    final seen = repository.watchPostTexts('org-1').map((texts) => texts.keys);
    final arrivals = expectLater(
      seen,
      emitsThrough(unorderedEquals(['post-1'])),
    );
    await addPost('post-1');
    await arrivals;
  });
}

class _Functions extends Fake implements FirebaseFunctions {}
