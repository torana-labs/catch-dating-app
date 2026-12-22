import 'package:catch_organizers/data/organizer_page_proof_repository.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Functions functions;
  late FakeFirebaseFirestore firestore;
  late OrganizerPageProofRepository repository;

  setUp(() {
    functions = _Functions();
    firestore = FakeFirebaseFirestore();
    repository = OrganizerPageProofRepository(functions, firestore);
  });

  test('offers only the ways that work for this page now', () async {
    functions.response = {
      'organizerId': 'org-1',
      'catchInstagramHandle': 'outmore.test',
      'methods': [
        {
          'method': 'instagramMessage',
          'available': true,
          'proofTarget': 'lanternlane.social',
          'unavailableReason': null,
        },
        {
          'method': 'lumaDescription',
          'available': false,
          'proofTarget': 'https://luma.com/lantern-lane',
          'unavailableReason': 'turnedOff',
        },
        {
          'method': 'carrierPigeon',
          'available': true,
          'proofTarget': 'loft',
          'unavailableReason': null,
        },
      ],
    };

    final ways = await repository.fetchOptions('org-1');

    expect(functions.name, 'getOrganizerClaimVerificationOptions');
    expect(functions.payload, {
      'organizerId': 'org-1',
      'purpose': 'importVerification',
    });
    expect(ways.catchInstagramHandle, 'outmore.test');
    expect(ways.options, [
      const OrganizerProofOption(
        method: OrganizerProofMethod.instagramMessage,
        target: 'lanternlane.social',
      ),
    ]);
  });

  test('a code names its purpose and keeps the exact text to paste', () async {
    functions.response = {
      'attemptId': 'attempt-1',
      'organizerId': 'org-1',
      'method': 'lumaDescription',
      'code': '482173',
      'proofText': 'catch-482173',
      'proofTarget': 'https://luma.com/lantern-lane',
      'catchInstagramHandle': null,
      'expiresAt': '2026-12-22T10:30:00.000Z',
    };

    final attempt = await repository.start(
      organizerId: 'org-1',
      method: OrganizerProofMethod.lumaDescription,
    );

    expect(functions.name, 'startOrganizerClaimVerification');
    expect(functions.payload, {
      'organizerId': 'org-1',
      'method': 'lumaDescription',
      'purpose': 'importVerification',
    });
    expect(attempt.proofText, 'catch-482173');
    expect(attempt.expiresAt, DateTime.utc(2026, 12, 22, 10, 30));
  });

  test('a code that is missing its text is an error, not a blank', () async {
    functions.response = {'attemptId': 'attempt-1'};
    await expectLater(
      repository.start(
        organizerId: 'org-1',
        method: OrganizerProofMethod.instagramMessage,
      ),
      throwsA(anything),
    );
  });

  test('a check says why the calendar did not count', () async {
    functions.response = {
      'attemptId': 'attempt-1',
      'status': 'awaitingProof',
      'claimRequestId': null,
      'lastRejection': 'pageUnavailable',
    };

    expect(
      await repository.check('attempt-1'),
      const OrganizerProofProgress(
        OrganizerProofStatus.waiting,
        OrganizerProofRejection.pageUnavailable,
      ),
    );
    expect(functions.name, 'confirmOrganizerClaimVerification');
    expect(functions.payload, {'attemptId': 'attempt-1'});
  });

  test('follows the attempt the server updates', () async {
    final attempt = firestore
        .collection(OrganizerPageProofRepository.attempts)
        .doc('attempt-1');
    await attempt.set({'status': 'awaitingProof', 'lastRejection': null});
    final seen = expectLater(
      repository.watch('attempt-1'),
      emitsInOrder([
        OrganizerProofProgress.waiting,
        const OrganizerProofProgress(
          OrganizerProofStatus.waiting,
          OrganizerProofRejection.wrongSender,
        ),
        const OrganizerProofProgress(OrganizerProofStatus.verified),
      ]),
    );
    await pumpEventQueue();
    await attempt.update({
      'lastRejection': {'reason': 'wrongSender', 'at': Timestamp.now()},
    });
    await pumpEventQueue();
    await attempt.update({'status': 'verified', 'lastRejection': null});
    await seen;
  });

  test('tells a page that needs proof from any other refusal', () async {
    Future<Object> refusal(Object? details) async {
      functions.error = FirebaseFunctionsException(
        code: 'failed-precondition',
        message: 'server words',
        details: details,
      );
      try {
        await repository.fetchOptions('org-1');
      } on Object catch (error) {
        return error;
      }
      return fail('expected a refusal');
    }

    final needed = await refusal({'reason': 'import_verification_required'});
    final done = await refusal({'reason': 'import_verification_not_needed'});
    final other = await refusal(null);

    expect(
      [
        for (final error in [needed, done, other])
          isOrganizerProofNeeded(error),
      ],
      [true, false, false],
    );
    expect(
      [
        for (final error in [needed, done, other]) isOrganizerProofDone(error),
      ],
      [false, true, false],
    );
  });
}

class _Functions extends Fake implements FirebaseFunctions {
  Object? response;
  Object? error;
  Object? payload;
  String? name;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    this.name = name;
    return _Callable((value) {
      payload = value;
      if (error case final error?) throw error;
      return response;
    });
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.respond);
  final Object? Function(Object?) respond;
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result(respond(parameters) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);
  @override
  final T data;
}
