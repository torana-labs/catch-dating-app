import 'package:catch_forms/data/host_application_repository.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sends each move, and its note only when one goes with it', () async {
    final functions = _Functions();
    final outcomes = await HostApplicationRepository(functions)
        .sortApplications(
          organizerId: 'org-1',
          moves: const [
            HostApplicationMove(
              applicationId: 'app-1',
              pile: HostApplicationPile.maybe,
            ),
            HostApplicationMove(
              applicationId: 'app-2',
              pile: null,
              note: (text: '  ', expectedRevision: 3),
            ),
          ],
        );
    expect(functions.names, ['sortOrganizerApplications']);
    expect(functions.payloads.single, {
      'organizerId': 'org-1',
      'applications': [
        {'applicationId': 'app-1', 'pile': 'maybe'},
        {
          'applicationId': 'app-2',
          'pile': null,
          'reviewNote': null,
          'expectedRevision': 3,
        },
      ],
    });
    expect(outcomes, {
      'app-1': HostApplicationSortOutcome.saved,
      'app-2': HostApplicationSortOutcome.saved,
    });
  });

  test('a long pile goes a hundred at a time', () async {
    final functions = _Functions();
    final outcomes = await HostApplicationRepository(functions)
        .sortApplications(
          organizerId: 'org-1',
          moves: [
            for (var index = 0; index < 101; index++)
              HostApplicationMove(
                applicationId: 'app-$index',
                pile: HostApplicationPile.notNow,
              ),
          ],
        );
    expect(functions.payloads.map((sent) => _applications(sent).length), [
      100,
      1,
    ]);
    expect(outcomes, hasLength(101));
  });
}

List<Object?> _applications(Map<String, Object?> payload) =>
    payload['applications']! as List<Object?>;

class _Functions extends Fake implements FirebaseFunctions {
  final names = <String>[];
  final payloads = <Map<String, Object?>>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
    return _Callable((payload) {
      payloads.add(payload);
      return {
        'applications': [
          for (final row in _applications(payload))
            {
              'applicationId': (row! as Map<String, Object?>)['applicationId'],
              'outcome': 'saved',
            },
        ],
      };
    });
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.answer);

  final Object? Function(Map<String, Object?> payload) answer;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result<T>(answer(Map<String, Object?>.from(parameters as Map)) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
