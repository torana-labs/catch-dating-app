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

  group('how much can still be sent', () {
    Map<String, Object?> answer({bool available = true, int left = 0}) => {
      'updates': {'limit': 3, 'days': 7, 'left': 1, 'nextAtMillis': null},
      'whatsapp': {
        'available': available,
        'limit': 4,
        'days': 30,
        'left': left,
        'nextAtMillis': left == 0 ? 1000 : null,
      },
    };
    OrganizerPostsRepository answering(Object? Function() run) =>
        OrganizerPostsRepository(firestore, _Functions(run));

    test(
      'the server says how many are left and when the next can go',
      () async {
        final none = await answering(
          answer.call,
        ).followerUpdateAllowance('org-1');
        expect(none!.nextUpdateAt, isNull);
        expect(none.whatsapp!.left, 0);
        expect(none.whatsapp!.limit, 4);
        expect(none.whatsapp!.nextAt!.millisecondsSinceEpoch, 1000);

        final some = await answering(
          () => answer(left: 2),
        ).followerUpdateAllowance('org-1');
        expect(some!.whatsapp!.left, 2);
        expect(some.whatsapp!.nextAt, isNull);
      },
    );

    test('updates that do not go out on WhatsApp show no count', () async {
      final answered = await answering(
        () => answer(available: false),
      ).followerUpdateAllowance('org-1');
      expect(answered!.whatsapp, isNull);
    });

    test('a server that does not count yet leaves it out', () async {
      final repository = answering(
        () => throw FirebaseFunctionsException(
          code: 'not-found',
          message: 'NOT_FOUND',
        ),
      );
      expect(await repository.followerUpdateAllowance('org-1'), isNull);
    });

    test('a lost answer is a failure, not an allowance', () async {
      final repository = answering(
        () => throw FirebaseFunctionsException(
          code: 'unavailable',
          message: 'No connection.',
        ),
      );
      await expectLater(
        repository.followerUpdateAllowance('org-1'),
        throwsException,
      );
    });
  });
}

class _Functions extends Fake implements FirebaseFunctions {
  _Functions([this._run]);

  final Object? Function()? _run;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable((_) => _run!());
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this._answer);

  final Object? Function(Map<Object?, Object?> data) _answer;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result<T>(_answer(parameters as Map<Object?, Object?>) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
