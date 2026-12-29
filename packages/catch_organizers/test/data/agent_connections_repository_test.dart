import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/domain/agent_activity.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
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
  'memberUid': 'member-1',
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

final _approvalId = 'ap_${'a' * 24}';

Map<String, Object?> _approvalData({
  String status = 'pending',
  String hash = 'hash-1',
}) => {
  'approvalId': _approvalId,
  'organizerId': 'org-1',
  'agentName': 'Example\u202E Agent',
  'commandId': 'message.event-update',
  'status': status,
  'previewHash': hash,
  'summary': {
    'headline': 'Update to 38 guests of Harbor Night Run',
    'lines': ['Doors open at 7 now.'],
  },
  'requestedAt': '2026-12-22T14:00:00.000Z',
  'approveBy': '2026-12-23T14:00:00.000Z',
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
    expect(agent.memberUid, 'member-1');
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

  group('requests', () {
    Future<AgentApproval> one([Map<String, Object?>? data]) async {
      functions.response = {
        'approvals': [data ?? _approvalData()],
      };
      return (await repository.approvals()).single;
    }

    test('are read with every field', () async {
      final approval = await one();
      expect(functions.name, 'listAgentApprovals');
      expect(functions.payload, isEmpty);
      expect(approval.id, _approvalId);
      expect(approval.agentName, 'Example Agent');
      expect(approval.headline, 'Update to 38 guests of Harbor Night Run');
      expect(approval.lines, ['Doors open at 7 now.']);
      expect(approval.approveBy, DateTime.utc(2026, 12, 23, 14));
      expect(approval.started, isFalse);
      expect((await one(_approvalData(status: 'approving'))).started, isTrue);
    });

    test('one it cannot read fails the list', () async {
      await expectLater(one({'approvalId': 'x'}), throwsA(isA<AppException>()));
    });

    test('are answered for the version shown, with time to send', () async {
      final approval = await one();
      functions.response = {
        'status': 'changed',
        'approval': _approvalData(hash: 'hash-2'),
      };
      final answer = await repository.decide(
        approval,
        AgentApprovalDecision.approve,
      );
      expect(functions.name, 'decideAgentApproval');
      expect(functions.payload, {
        'approvalId': _approvalId,
        'decision': 'approve',
        'previewHash': 'hash-1',
        'surface': 'catch_host',
      });
      expect(functions.options?.timeout, const Duration(seconds: 120));
      expect(answer.result, AgentApprovalResult.changed);
      expect(answer.approval.previewHash, 'hash-2');
    });

    test('tell a request that is over from a worded refusal and from no '
        'answer', () async {
      final approval = await one();
      Future<AppException> failure(FirebaseFunctionsException error) async {
        functions.error = error;
        try {
          await repository.decide(approval, AgentApprovalDecision.approve);
        } on AppException catch (error) {
          return error;
        }
        fail('It should have failed.');
      }

      expect(
        (await failure(
          _Refusal('not-found', "This request isn't waiting any more."),
        )).code,
        AgentApprovalErrorCodes.gone,
      );
      final refused = await failure(
        _Refusal('failed-precondition', 'Nothing was sent.', {
          'reason': 'command_refused',
        }),
      );
      expect(refused.code, AgentApprovalErrorCodes.refused);
      expect(refused.message, 'Nothing was sent.');
      for (final error in [
        _Refusal('internal', 'INTERNAL'),
        _Refusal('deadline-exceeded', 'DEADLINE_EXCEEDED'),
        // The function isn't deployed yet: the request still waits.
        _Refusal('not-found', 'NOT_FOUND'),
      ]) {
        expect(
          (await failure(error)).code,
          isNot(startsWith('agent-approval')),
        );
      }
    });
  });

  test('reads a page of activity and keeps an unknown outcome', () async {
    functions.response = {
      'today': {'people': 48, 'exports': 1},
      'entries': [
        for (final (id, outcome) in [('a', 'asked'), ('b', 'teleported')])
          {
            'activityId': id,
            'action': 'people.search',
            'outcome': outcome,
            'people': 48,
            'files': 0,
            'at': '2026-12-22T14:05:00.000Z',
          },
      ],
      'nextCursor': 'next',
    };
    final log = await repository.activity(
      organizerId: 'org-1',
      connectionId: 'connection-000000000001',
      cursor: 'here',
    );
    expect(functions.name, 'listAgentActivity');
    expect(functions.payload, {
      'organizerId': 'org-1',
      'connectionId': 'connection-000000000001',
      'cursor': 'here',
    });
    expect(log.entries.map((entry) => entry.outcome), [
      AgentActivityOutcome.asked,
      null,
    ]);
    expect((log.peopleToday, log.filesToday, log.nextCursor), (48, 1, 'next'));
  });
}

class _Refusal extends Fake implements FirebaseFunctionsException {
  _Refusal(this.code, this.message, [this.details]);

  @override
  final String code;
  @override
  final String message;
  @override
  final Object? details;
  @override
  final String plugin = 'firebase_functions';
}

class _Functions extends Fake implements FirebaseFunctions {
  Object? response;
  Object? payload;
  String? name;
  HttpsCallableOptions? options;
  FirebaseFunctionsException? error;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    this.name = name;
    this.options = options;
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
