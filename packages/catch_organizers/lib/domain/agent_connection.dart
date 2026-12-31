import 'package:meta/meta.dart';

/// One outside AI agent a team member connected to an organizer. It acts as
/// that member until someone disconnects it.
@immutable
class AgentConnection {
  const AgentConnection({
    required this.id,
    required this.agentName,
    required this.memberName,
    required this.mine,
    required this.scopeTitles,
    required this.connectedAt,
    required this.lastActiveAt,
    this.memberUid,
  });

  final String id;

  /// The name the agent gave itself; null when nothing readable is left.
  final String? agentName;

  /// Who connected it; null when their name is not known, such as after they
  /// left the team.
  final String? memberName;

  /// The account that connected it; null from a server that doesn't say.
  final String? memberUid;

  /// The signed-in member connected it.
  final bool mine;

  /// What it may do, as the server words it.
  final List<String> scopeTitles;
  final DateTime connectedAt;

  /// When it last asked for a token, which is within an hour before its last
  /// call.
  final DateTime lastActiveAt;
}

/// The agents connected to [organizerId], from a `listAgentConnections`
/// answer. An agent it cannot read fails the whole list: leaving one out
/// would say nothing else has access. A scope this version does not know
/// keeps the server's title.
List<AgentConnection> agentConnectionsFromCallableData(
  Object? data, {
  required String organizerId,
}) {
  if (data case {'organizers': final List<Object?> organizers}) {
    for (final organizer in organizers) {
      if (organizer case {
        'organizerId': final String id,
        'agents': final List<Object?> agents,
      } when id == organizerId) {
        return List.unmodifiable(agents.map(_agent));
      }
    }
  }
  throw const FormatException('Invalid agent connections response.');
}

AgentConnection _agent(Object? data) {
  if (data case {
    'connectionId': final String id,
    'agentName': final String agentName,
    'memberName': final String? memberName,
    'mine': final bool mine,
    'scopes': final List<Object?> scopes,
    'connectedAt': final String connectedAt,
    'lastActiveAt': final String lastActiveAt,
  } when id.isNotEmpty) {
    return AgentConnection(
      id: id,
      agentName: agentShownName(agentName),
      memberName: memberName == null ? null : agentShownName(memberName),
      memberUid: switch (data) {
        {'memberUid': final String uid} when uid.isNotEmpty => uid,
        _ => null,
      },
      mine: mine,
      scopeTitles: [
        for (final scope in scopes)
          if (scope case {
            'title': final String title,
          } when title.trim().isNotEmpty)
            title.trim(),
      ],
      connectedAt: DateTime.parse(connectedAt),
      lastActiveAt: DateTime.parse(lastActiveAt),
    );
  }
  throw const FormatException('Invalid agent connection.');
}

// Control characters and marks that reorder the text around them.
final _unsafeInName = RegExp(
  r'[\u0000-\u001F\u007F-\u009F\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]',
);

/// A name somebody else chose, without the characters that could rewrite the
/// sentence it sits in; null when nothing is left.
String? agentShownName(String name) {
  final shown = name.replaceAll(_unsafeInName, '').trim();
  return shown.isEmpty ? null : shown;
}
