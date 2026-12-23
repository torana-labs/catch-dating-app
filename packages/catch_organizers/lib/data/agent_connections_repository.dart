import 'package:catch_account/account.dart';
import 'package:catch_organizers/domain/agent_activity.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_tags.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show
        DisconnectAgentCallableRequest,
        ListAgentActivityCallableRequest,
        ListAgentConnectionsCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'agent_connections_repository.g.dart';

/// The outside AI agents connected to an organizer, what they did and what
/// they ask for. The server decides who sees what: the owner every team
/// member's agents, anyone else their own. Only the member who connected an
/// agent sees and answers its requests.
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

  /// A page of what one agent did in the last 30 days, newest first.
  Future<AgentActivityLog> activity({
    required String organizerId,
    required String connectionId,
    String? cursor,
  }) => _call(
    'listAgentActivity',
    ListAgentActivityCallableRequest(
      organizerId: organizerId,
      connectionId: connectionId,
      cursor: cursor,
    ).toJson(),
    agentActivityFromCallableData,
    action: 'list agent activity',
  );

  /// Everything the signed-in member's agents ask them to approve, for any
  /// organizer they manage, newest first.
  Future<List<AgentApproval>> approvals() => _call(
    'listAgentApprovals',
    const {},
    agentApprovalsFromCallableData,
    action: 'list agent requests',
  );

  /// Answers [approval], for the version it holds. Approving runs the
  /// request, which may message a whole guest list, so it waits as long as
  /// the server may take. Fails with an [AgentApprovalErrorCodes] code when
  /// the server says why.
  Future<({AgentApprovalResult result, AgentApproval approval})> decide(
    AgentApproval approval,
    AgentApprovalDecision decision,
  ) => _call(
    'decideAgentApproval',
    {
      'approvalId': approval.id,
      'decision': decision.name,
      'previewHash': approval.previewHash,
      'surface': 'catch_host',
    },
    agentApprovalResultFromCallableData,
    action: 'answer an agent request',
    options: HttpsCallableOptions(timeout: const Duration(seconds: 120)),
    mapper: _approvalError,
  );

  static AppException? _approvalError(
    Object error,
    StackTrace stackTrace,
    BackendErrorContext context,
  ) {
    final missing = mapMissingCallableAsUnavailable(error, stackTrace, context);
    if (missing != null || error is! FirebaseFunctionsException) return missing;
    final message = error.message?.trim() ?? '';
    final gone = error.code == 'not-found';
    // The server words the refusals that carry a reason.
    final worded = switch (error.details) {
      {'reason': String _} => message.isNotEmpty,
      _ => false,
    };
    if (!gone && !worded) return null;
    return BackendOperationException(
      code: gone
          ? AgentApprovalErrorCodes.gone
          : AgentApprovalErrorCodes.refused,
      message: message,
      cause: error,
      stackTrace: stackTrace,
      context: context,
    );
  }

  Future<T> _call<T>(
    String name,
    Map<String, Object?> payload,
    T Function(Object?) read, {
    required String action,
    HttpsCallableOptions? options,
    BackendErrorMapper mapper = mapMissingCallableAsUnavailable,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name, options: options)
          .call<Object?>(payload);
      return read(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: name,
    ),
    mapper: mapper,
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

/// What the signed-in member's agents ask them to approve, for any organizer
/// they manage. Requests arrive while Today or Connected agents is hidden, so
/// every return reads them again. Keyed by the signed-in period.
@riverpod
Future<List<AgentApproval>> agentApprovals(
  Ref ref,
  AuthenticatedSession session,
) async {
  final lease = ref.retain(CachePolicies.hostCustomerRecords);
  ref.providesTags({OrganizerTags.agentApprovals});
  final approvals = await ref
      .watch(agentConnectionsRepositoryProvider)
      .approvals();
  if (ref.mounted) lease.markFetched(ref.read(appClockProvider).now());
  return approvals;
}

/// What one connected agent did in the last 30 days, a page at a time.
@riverpod
class AgentActivity extends _$AgentActivity {
  @override
  Future<AgentActivityLog> build({
    required String organizerId,
    required String connectionId,
  }) => ref
      .watch(agentConnectionsRepositoryProvider)
      .activity(organizerId: organizerId, connectionId: connectionId);

  /// Reads the next page. A failure keeps what is shown.
  Future<void> loadMore() async {
    final shown = state.value;
    final cursor = shown?.nextCursor;
    if (shown == null || cursor == null) return;
    final older = await ref
        .read(agentConnectionsRepositoryProvider)
        .activity(
          organizerId: organizerId,
          connectionId: connectionId,
          cursor: cursor,
        );
    if (ref.mounted) state = AsyncData(shown.followedBy(older));
  }
}
