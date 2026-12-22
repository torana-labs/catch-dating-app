import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_tags.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show DisconnectAgentCallableRequest, ListAgentConnectionsCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'agent_connections_repository.g.dart';

/// The outside AI agents connected to an organizer. The server decides who
/// sees what: the owner every team member's agents, anyone else their own.
class AgentConnectionsRepository {
  const AgentConnectionsRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<List<AgentConnection>> list(String organizerId) => _call(
    'listAgentConnections',
    ListAgentConnectionsCallableRequest(organizerId: organizerId).toJson(),
    (data) => agentConnectionsFromCallableData(data, organizerId: organizerId),
    action: 'list connected agents',
  );

  /// Ends the agent's access. Repeating it for the same connection is
  /// harmless.
  Future<void> disconnect({
    required String organizerId,
    required String connectionId,
  }) => _call(
    'disconnectAgent',
    DisconnectAgentCallableRequest(
      organizerId: organizerId,
      connectionId: connectionId,
    ).toJson(),
    (data) {
      if (data case {'disconnected': true}) return;
      throw const FormatException('Invalid disconnect response.');
    },
    action: 'disconnect an agent',
  );

  Future<T> _call<T>(
    String name,
    Map<String, Object?> payload,
    T Function(Object?) read, {
    required String action,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return read(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: name,
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

@riverpod
AgentConnectionsRepository agentConnectionsRepository(Ref ref) =>
    AgentConnectionsRepository(ref.watch(firebaseFunctionsProvider));

/// The agents connected to one organizer, newest connection first, read once
/// per visit and again once one is disconnected.
@riverpod
Future<List<AgentConnection>> agentConnections(Ref ref, String organizerId) {
  ref.providesTags({OrganizerTags.connectedAgents(organizerId)});
  return ref.watch(agentConnectionsRepositoryProvider).list(organizerId);
}
