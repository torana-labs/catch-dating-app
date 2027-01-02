import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final hash = List.filled(64, 'a').join();
  Map<String, Object?> projection([
    Map<String, Object?> preferences = const {},
  ]) => {
    'organizerId': 'club-1',
    'city': {'cityId': 'in-mh-mumbai', 'marketId': 'in-mh-mumbai'},
    'timezone': null,
    'organizerDefaultsRevision': null,
    'basicsReviewedHash': hash,
    'preferencesRevision': 0,
    'preferences': preferences,
    'preferencesHash': hash,
    'reviewedDefaultsHash': hash,
  };

  test(
    'read accepts sparse private preferences and nullable public basics',
    () {
      final current = ManagerEventSetupDefaults.fromResponse(
        projection({
          'collectionPreference': 'manualInstructions',
          'paymentInstructions': 'Pay on arrival',
        }),
      );
      expect(current.organizerDefaultsRevision, isNull);
      expect(current.preferencesRevision, 0);
      expect(current.preferences.paymentInstructions, 'Pay on arrival');
      expect(current.preferences.currency, isNull);
      expect(
        current.preferences.toSparseJson().containsKey('currency'),
        isFalse,
      );
      final legacy = ManagerEventSetupDefaults.fromResponse({
        ...projection({'timezone': 'Asia/Kolkata'}),
        'timezone': 'Asia/Kolkata',
        'organizerDefaultsRevision': 7,
      });
      expect(legacy.preferencesRevision, 0);
      expect(legacy.organizerDefaultsRevision, 7);
    },
  );

  test('private timezone mirrors the effective projection and can clear', () {
    final current = ManagerEventSetupDefaults.fromResponse({
      ...projection({'timezone': 'Asia/Kolkata'}),
      'timezone': 'Asia/Kolkata',
      'organizerDefaultsRevision': 1,
      'preferencesRevision': 1,
    });
    expect(current.timezone, 'Asia/Kolkata');
    final request = ManagerEventSetupDefaultsUpdateRequest.forChange(
      current: current,
      requestId: 'timezone-1',
      next: current.preferences.copyWith(timezone: null),
    );
    expect(request.changes, {
      'timezone': {'mode': 'clear'},
    });
    expect(
      () => ManagerEventSetupDefaults.fromResponse({
        ...projection({'timezone': 'UTC'}),
        'timezone': null,
      }),
      throwsFormatException,
    );
  });

  test('read rejects null or unknown private preference', () {
    expect(
      () => ManagerEventSetupDefaults.fromResponse(
        projection({'paymentInstructions': null}),
      ),
      throwsFormatException,
    );
    expect(
      () => ManagerEventSetupDefaults.fromResponse(
        projection({'externalAccountToken': 'secret'}),
      ),
      throwsFormatException,
    );
  });

  test('update uses exact revision and reviewed hash with set and clear', () {
    final current = ManagerEventSetupDefaults.fromResponse(
      projection({'paymentInstructions': 'Pay on arrival', 'currency': 'INR'}),
    );
    final next = current.preferences.copyWith(
      paymentInstructions: null,
      offerValidityMinutes: 1440,
    );
    final request = ManagerEventSetupDefaultsUpdateRequest.forChange(
      current: current,
      requestId: 'abcdefghi123',
      next: next,
    );
    expect(request.isValid, isTrue);
    expect(request.expectedRevision, 0);
    expect(request.reviewedDefaultsHash, hash);
    expect(request.changes, {
      'paymentInstructions': {'mode': 'clear'},
      'offerValidityMinutes': {'mode': 'set', 'value': 1440},
    });
    expect(
      ManagerEventSetupDefaultsUpdateRequest.fromJson(
        request.toJson(),
      ).toJson(),
      request.toJson(),
    );
    expect(request.toJson().toString(), isNot(contains('null')));
  });

  test('a change made from older defaults names the newest revision', () {
    final read = ManagerEventSetupDefaults.fromResponse(
      projection({'currency': 'INR'}),
    );
    final newest = ManagerEventSetupDefaults.fromResponse({
      ...projection({'currency': 'USD', 'refundPolicy': 'flexible'}),
      'organizerDefaultsRevision': 4,
      'preferencesRevision': 4,
      'reviewedDefaultsHash': 'b' * 64,
    });
    final request = ManagerEventSetupDefaultsUpdateRequest.forChange(
      current: read,
      on: newest,
      requestId: 'second-change-1',
      next: read.preferences.copyWith(offerValidityMinutes: 1440),
    );
    expect(request.expectedRevision, 4);
    expect(request.reviewedDefaultsHash, 'b' * 64);
    expect(request.changes, {
      'offerValidityMinutes': {'mode': 'set', 'value': 1440},
    });
  });

  test('an update from defaults that moved on has a code of its own', () {
    final request = ManagerEventSetupDefaultsUpdateRequest(
      organizerId: 'club-1',
      requestId: 'moved-on-1',
      expectedRevision: 0,
      reviewedDefaultsHash: hash,
      changes: const {
        'currency': {'mode': 'set', 'value': 'INR'},
      },
    );
    Matcher fails(String code) =>
        throwsA(isA<AppException>().having((e) => e.code, 'code', code));
    expect(
      ManagerEventSetupDefaultsRepository(_Refusing('aborted')).update(request),
      fails(managerDefaultsChangedCode),
    );
    expect(
      ManagerEventSetupDefaultsRepository(
        _Refusing('permission-denied'),
      ).update(request),
      fails('permission-denied'),
    );
  });

  test('receipt rejects malformed replay and changed revision', () {
    expect(
      () => ManagerEventSetupDefaultsUpdateReceipt.fromResponse({
        'appliedRevision': 1,
        'current': {...projection(), 'preferencesRevision': 1},
        'replayed': 'false',
      }),
      throwsFormatException,
    );
    expect(
      () => ManagerEventSetupDefaultsUpdateReceipt.fromResponse({
        'appliedRevision': 2,
        'current': {...projection(), 'preferencesRevision': 1},
        'replayed': false,
      }),
      throwsFormatException,
    );
  });

  test('the deprecated payment page is read but never kept or sent', () {
    final preferences = ManagerEventSetupPreferences.fromSparseJson({
      'currency': 'INR',
      'reusablePaymentPage': {
        'url': 'https://example.com/pay',
        'reusableForEvents': true,
      },
    });
    expect(preferences.toSparseJson(), {'currency': 'INR'});
    expect(
      () => ManagerEventSetupPreferences.fromSparseJson({
        'reusablePaymentPage': {
          'url': 'https://example.com/pay',
          'reusableForEvents': false,
        },
      }),
      throwsFormatException,
    );
  });
}

/// Functions whose every call is turned down with [code].
class _Refusing extends Fake implements FirebaseFunctions {
  _Refusing(this.code);

  final String code;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _RefusedCall(code);
}

class _RefusedCall extends Fake implements HttpsCallable {
  _RefusedCall(this.code);

  final String code;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      throw FirebaseFunctionsException(code: code, message: 'Not this time.');
}
