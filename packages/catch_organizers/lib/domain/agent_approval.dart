import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:meta/meta.dart';

/// Something the signed-in member's own agent asked them to approve, in the
/// server's words. Nothing happens until they answer.
@immutable
class AgentApproval {
  const AgentApproval({
    required this.id,
    required this.organizerId,
    required this.agentName,
    required this.headline,
    required this.lines,
    required this.previewHash,
    required this.askedAt,
    required this.approveBy,
    this.started = false,
    this.eventId,
  });

  final String id;
  final String organizerId;

  /// The name the agent gave itself; null when nothing readable is left.
  final String? agentName;

  /// What would happen: "Update to 38 guests of Harbor Night Run".
  final String headline;

  /// The rest of it, the text to send included, exactly as it will go out.
  final List<String> lines;

  /// Names the version shown. The answer carries it, so a newer version is
  /// never approved unseen.
  final String previewHash;
  final DateTime askedAt;
  final DateTime approveBy;

  /// It was approved already and stopped partway: it can only be finished.
  final bool started;

  /// The event whose whole plan this would approve, on its own web page; null
  /// for anything else.
  final String? eventId;
}

/// What the member answered.
enum AgentApprovalDecision { approve, decline }

/// How an answer ended.
enum AgentApprovalResult {
  /// It ran; the request now says what happened.
  approved,
  declined,

  /// Something changed since the preview. Nothing ran, and the request holds
  /// the new version to review.
  changed,
}

/// The codes `AgentApprovalsRepository.decide` fails with, for the screen to
/// word. Any other failure may have been cut off after the server answered;
/// answering again is safe, since one request never runs twice.
abstract final class AgentApprovalErrorCodes {
  /// The request is over: answered, expired or its agent disconnected.
  static const gone = 'agent-approval-gone';

  /// The server said why not; the exception's message is its words.
  static const refused = 'agent-approval-refused';
}

/// The requests in a `listAgentApprovals` answer, newest first. One it cannot
/// read fails the list, which would otherwise hide something waiting.
List<AgentApproval> agentApprovalsFromCallableData(Object? data) {
  if (data case {'approvals': final List<Object?> approvals}) {
    return List.unmodifiable(approvals.map(_approval));
  }
  throw const FormatException('Invalid agent approvals response.');
}

/// A `decideAgentApproval` answer.
({AgentApprovalResult result, AgentApproval approval})
agentApprovalResultFromCallableData(Object? data) {
  if (data case {'status': final String status, 'approval': final approval}) {
    final result = AgentApprovalResult.values.asNameMap()[status];
    if (result != null) {
      return (result: result, approval: _approval(approval));
    }
  }
  throw const FormatException('Invalid agent approval response.');
}

AgentApproval _approval(Object? data) {
  if (data case {
    'approvalId': final String id,
    'organizerId': final String organizerId,
    'agentName': final String agentName,
    'status': final String status,
    'previewHash': final String previewHash,
    'summary': {
      'headline': final String headline,
      'lines': final List<Object?> lines,
    },
    'requestedAt': final String askedAt,
    'approveBy': final String approveBy,
  } when id.isNotEmpty && lines.every((line) => line is String)) {
    return AgentApproval(
      id: id,
      eventId: data['eventId'] as String?,
      organizerId: organizerId,
      agentName: agentShownName(agentName),
      headline: headline,
      lines: List.unmodifiable(lines.cast<String>()),
      previewHash: previewHash,
      askedAt: DateTime.parse(askedAt),
      approveBy: DateTime.parse(approveBy),
      started: status == 'approving',
    );
  }
  throw const FormatException('Invalid agent approval.');
}
