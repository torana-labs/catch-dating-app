import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Functions functions;
  late OrganizerWebAddressRepository repository;

  setUp(() {
    functions = _Functions();
    repository = OrganizerWebAddressRepository(functions);
  });

  test('reads a waiting address with the records to add', () async {
    functions.response = _answer(_domain());

    final standing = await repository.read('org-1');

    expect(functions.name, 'getOrganizerDomain');
    expect(functions.payload, {'organizerId': 'org-1'});
    expect(standing.available, isTrue);
    expect(standing.canManage, isTrue);
    final address = standing.address!;
    expect(address.status, WebAddressStatus.waiting);
    expect(address.problem, WebAddressProblem.ownershipMissing);
    expect(address.records.map((record) => record.type), [
      WebAddressRecordType.cname,
      WebAddressRecordType.txt,
      WebAddressRecordType.forward,
    ]);
    expect(address.addBy, DateTime.fromMillisecondsSinceEpoch(1700604800000));
  });

  test('a change names the exact address and try it was made on', () async {
    functions.response = _answer(_domain(status: 'active', problem: null));
    final address = OrganizerWebAddress.fromJson(_domain());

    await repository.request('org-1', 'example-events.test');
    expect(functions.name, 'requestOrganizerDomain');
    expect(functions.payload, {
      'organizerId': 'org-1',
      'hostname': 'example-events.test',
    });
    for (final (name, send) in [
      ('checkOrganizerDomain', repository.check),
      ('removeOrganizerDomain', repository.remove),
    ]) {
      final standing = await send('org-1', address);
      expect(functions.name, name);
      expect(functions.payload, {
        'organizerId': 'org-1',
        'hostname': 'www.example-events.test',
        'generation': 2,
      });
      expect(standing.address!.status, WebAddressStatus.live);
    }
  });

  test('knows when web addresses are switched off', () async {
    functions.response = {
      ..._answer(null),
      'canManage': false,
      'manageBlockedReason': 'featureDisabled',
    };
    final standing = await repository.read('org-1');
    expect(standing.available, isFalse);
    expect(standing.address, isNull);
  });

  test("refuses another organizer's answer", () async {
    functions.response = {..._answer(null), 'organizerId': 'org-2'};
    await expectLater(repository.read('org-1'), throwsA(anything));
  });
}

Map<String, Object?> _answer(Map<String, Object?>? domain) => {
  'organizerId': 'org-1',
  'role': 'owner',
  'canManage': true,
  'manageBlockedReason': 'none',
  'domain': domain,
};

Map<String, Object?> _domain({
  String status = 'pendingDns',
  String? problem = 'dnsTxtMissing',
}) => {
  'hostname': 'www.example-events.test',
  'registrableDomain': 'example-events.test',
  'status': status,
  'generation': 2,
  'dnsInstructions': [
    {
      'type': 'CNAME',
      'name': 'www.example-events.test',
      'value': 'addresses.neutral.example',
      'purpose': 'routing',
    },
    {
      'type': 'TXT',
      'name': '_domain-verify.www.example-events.test',
      'value': 'domain-verification=example',
      'purpose': 'ownership',
    },
    {
      'type': 'redirect',
      'name': 'example-events.test',
      'value': 'https://www.example-events.test',
      'purpose': 'apexRedirect',
    },
  ],
  'problemCode': problem,
  'liveUrl': status == 'active' ? 'https://www.example-events.test/' : null,
  'pendingExpiresAtMillis': 1700604800000,
  'lapseRemovalAtMillis': null,
};

class _Functions extends Fake implements FirebaseFunctions {
  Object? response;
  String? name;
  Object? payload;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    this.name = name;
    return _Callable(this);
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.functions);

  final _Functions functions;

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) async {
    functions.payload = parameters;
    return _Result(functions.response as T);
  }
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
