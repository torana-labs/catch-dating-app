import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _agent({
  String name = 'Example Agent',
  String? member = 'Meher',
  List<Object?>? scopes,
}) => {
  'connectionId': 'connection-000000000001',
  'agentName': name,
  'memberName': member,
  'mine': true,
  'scopes':
      scopes ??
      [
        {
          'id': 'events:read',
          'title': 'See your events',
          'description': 'See your upcoming and past events.',
          'sensitive': false,
        },
      ],
  'connectedAt': '2026-12-12T09:30:00.000Z',
  'lastActiveAt': '2026-12-22T14:40:00.000Z',
};

Map<String, Object?> _answer(List<Object?> agents) => {
  'organizers': [
    {
      'organizerId': 'org-1',
      'name': 'Harbor Lane Runners',
      'role': 'owner',
      'agents': agents,
    },
  ],
};

void main() {
  late _Functions functions;
  late AgentConnectionsRepository repository;

  setUp(() {
    functions = _Functions();
    repository = AgentConnectionsRepository(functions);
  });

  test('asks for one organizer and reads every field', () async {
    functions.response = _answer([_agent()]);

    final agent = (await repository.list('org-1')).single;

    expect(functions.name, 'listAgentConnections');
    expect(functions.payload, {'organizerId': 'org-1'});
    expect(agent.id, 'connection-000000000001');
    expect(agent.agentName, 'Example Agent');
    expect(agent.memberName, 'Meher');
    expect(agent.mine, isTrue);
    expect(agent.scopeTitles, ['See your events']);
    expect(agent.connectedAt, DateTime.utc(2026, 12, 12, 9, 30));
    expect(agent.lastActiveAt, DateTime.utc(2026, 12, 22, 14, 40));
  });

  test('a scope this version does not know keeps its title', () async {
    functions.response = _answer([
      _agent(
        scopes: [
          {
            'id': 'moonbeams:write',
            'title': 'Send moonbeams',
            'description': 'Not invented yet.',
            'sensitive': true,
          },
          'something else entirely',
        ],
      ),
    ]);

    expect((await repository.list('org-1')).single.scopeTitles, [
      'Send moonbeams',
    ]);
  });

  test('names lose the characters that reorder text', () async {
    functions.response = _answer([
      _agent(name: 'Example\u202E Agent', member: '\u200F'),
    ]);

    final agent = (await repository.list('org-1')).single;
    expect(agent.agentName, 'Example Agent');
    expect(agent.memberName, isNull);
  });

  test('an agent it cannot read fails the list, never shortens it', () async {
    functions.response = _answer([
      _agent(),
      {'connectionId': 'connection-000000000002'},
    ]);
    await expectLater(repository.list('org-1'), throwsA(isA<AppException>()));

    functions.response = {'organizers': <Object?>[]};
    await expectLater(repository.list('org-1'), throwsA(isA<AppException>()));
  });

  test('disconnects one connection of one organizer', () async {
    functions.response = {'disconnected': true};

    await repository.disconnect(
      organizerId: 'org-1',
      connectionId: 'connection-000000000001',
    );

    expect(functions.name, 'disconnectAgent');
    expect(functions.payload, {
      'organizerId': 'org-1',
      'connectionId': 'connection-000000000001',
    });
  });

  test('an answer that does not confirm it is a failure', () async {
    functions.response = {'disconnected': false};
    await expectLater(
      repository.disconnect(
        organizerId: 'org-1',
        connectionId: 'connection-000000000001',
      ),
      throwsA(isA<AppException>()),
    );
  });
}

class _Functions extends Fake implements FirebaseFunctions {
  Object? response;
  Object? payload;
  String? name;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    this.name = name;
    return _Callable((value) {
      payload = value;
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
