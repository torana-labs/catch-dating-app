import 'dart:convert';

import 'package:catch_payments/data/organizer_key_connection_repository.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

const _callable = 'manageOrganizerKhaltiConnection';
const _id = 'kpc_0123456789abcdef0123456789abcdef';

Map<String, Object?> _response(List<Map<String, Object?>> connections) => {
  'connections': connections,
};

void main() {
  late TestFirebaseFunctions functions;
  late OrganizerKeyConnectionRepository repository;

  setUp(() {
    functions = TestFirebaseFunctions();
    repository = OrganizerKeyConnectionRepository(functions: functions);
  });

  TestHttpsCallable callable() =>
      functions.httpsCallable(_callable) as TestHttpsCallable;

  test('each action sends exactly the payload the contract allows', () async {
    callable().resultData = _response([
      {
        'connectionId': _id,
        'status': 'ready',
        'mode': 'live',
        'lastErrorCode': null,
      },
    ]);
    const khalti = OrganizerKeyPaymentProvider.khalti;

    await repository.list(provider: khalti, organizerId: 'org_test');
    await repository.connect(
      provider: khalti,
      organizerId: 'org_test',
      secretKey: 'live_secret_key_1',
    );
    await repository.check(
      provider: khalti,
      organizerId: 'org_test',
      connectionId: _id,
    );
    final connections = await repository.disconnect(
      provider: khalti,
      organizerId: 'org_test',
      connectionId: _id,
    );

    expect(callable().calls, [
      {
        'organizerId': 'org_test',
        'action': 'list',
        'connectionId': null,
        'secretKey': null,
      },
      {
        'organizerId': 'org_test',
        'action': 'connect',
        'connectionId': null,
        'secretKey': 'live_secret_key_1',
      },
      {
        'organizerId': 'org_test',
        'action': 'check',
        'connectionId': _id,
        'secretKey': null,
      },
      {
        'organizerId': 'org_test',
        'action': 'disconnect',
        'connectionId': _id,
        'secretKey': null,
      },
    ]);
    expect(connections, const [
      OrganizerKeyConnection(
        connectionId: _id,
        status: OrganizerKeyConnectionStatus.ready,
        mode: OrganizerKeyConnectionMode.live,
      ),
    ]);
  });

  test('reads a rejected key as needing attention', () async {
    callable().resultData = _response([
      {
        'connectionId': _id,
        'status': 'needsAttention',
        'mode': 'test',
        'lastErrorCode': 'keyRejected',
      },
    ]);
    final connection = (await repository.list(
      provider: OrganizerKeyPaymentProvider.khalti,
      organizerId: 'org_test',
    )).single;
    expect(connection.needsAttention, isTrue);
    expect(connection.live, isTrue);
    expect(connection.mode, OrganizerKeyConnectionMode.test);
    expect(connection.lastErrorCode, 'keyRejected');
  });

  test('a key the provider refuses becomes a domain error', () async {
    callable().error = TestFirebaseFunctionsException(
      code: 'invalid-argument',
      message: 'Khalti did not accept this key.',
    );
    await expectLater(
      repository.connect(
        provider: OrganizerKeyPaymentProvider.khalti,
        organizerId: 'org_test',
        secretKey: 'not_a_live_key',
      ),
      throwsA(
        isA<OrganizerKeyRejectedException>().having(
          (error) => error.provider,
          'provider',
          OrganizerKeyPaymentProvider.khalti,
        ),
      ),
    );
  });

  test('an unreachable provider stays a backend error', () async {
    callable().error = TestFirebaseFunctionsException(
      code: 'unavailable',
      message: 'Khalti could not be reached.',
    );
    await expectLater(
      repository.connect(
        provider: OrganizerKeyPaymentProvider.khalti,
        organizerId: 'org_test',
        secretKey: 'live_secret_key_1',
      ),
      throwsA(isA<AppException>()),
    );
  });

  test('rejects a response the contract does not allow', () {
    for (final data in <Object?>[
      null,
      const <String, Object?>{},
      _response([
        {'connectionId': _id, 'status': 'paused', 'mode': 'live'},
      ]),
      _response([
        {'connectionId': '', 'status': 'ready', 'mode': 'live'},
      ]),
    ]) {
      expect(
        () => organizerKeyConnectionsFromCallableData(data),
        throwsFormatException,
        reason: '$data',
      );
    }
  });

  test('each key-based provider serves the countries the payments catalog '
      'names', () {
    final catalog =
        jsonDecode(
              repoFile('contracts/catalogs/payments.json').readAsStringSync(),
            )
            as Map<String, Object?>;
    final providers = catalog['providers']! as Map<String, Object?>;
    for (final provider in OrganizerKeyPaymentProvider.values) {
      final entry = providers[provider.name]! as Map<String, Object?>;
      expect(
        provider.countries,
        (entry['countries']! as List<Object?>).cast<String>().toSet(),
        reason: provider.name,
      );
    }
    expect(OrganizerKeyPaymentProvider.forCountry('NP'), [
      OrganizerKeyPaymentProvider.khalti,
    ]);
    expect(OrganizerKeyPaymentProvider.forCountry('IN'), isEmpty);
  });
}
