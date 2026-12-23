import 'package:meta/meta.dart';

/// How one thing an agent did ended.
enum AgentActivityOutcome {
  done,
  previewed,
  saved,
  refused,
  failed,
  asked,
  approved,
  declined,
}

/// One thing a connected agent did.
@immutable
class AgentActivityEntry {
  const AgentActivityEntry({
    required this.id,
    required this.action,
    required this.outcome,
    required this.people,
    required this.at,
  });

  final String id;

  /// The command catalog's id of what it did (contracts/commands).
  final String action;

  /// Null for an outcome this version does not know.
  final AgentActivityOutcome? outcome;

  /// How many people's details it covered; 0 for none.
  final int people;
  final DateTime at;
}

/// What an agent did in the last 30 days, newest first, as far as it has
/// been read, and how much guest data it used today.
@immutable
class AgentActivityLog {
  const AgentActivityLog({
    required this.entries,
    required this.peopleToday,
    required this.filesToday,
    required this.nextCursor,
  });

  final List<AgentActivityEntry> entries;
  final int peopleToday;
  final int filesToday;

  /// Where the next page starts; null when there is no more.
  final String? nextCursor;

  /// This log with the page after it. An entry both hold is kept once.
  AgentActivityLog followedBy(AgentActivityLog older) {
    final known = {for (final entry in entries) entry.id};
    return AgentActivityLog(
      entries: List.unmodifiable([
        ...entries,
        ...older.entries.where((entry) => !known.contains(entry.id)),
      ]),
      peopleToday: older.peopleToday,
      filesToday: older.filesToday,
      nextCursor: older.nextCursor,
    );
  }
}

/// One page of a `listAgentActivity` answer.
AgentActivityLog agentActivityFromCallableData(Object? data) {
  if (data case {
    'today': {'people': final num people, 'exports': final num files},
    'entries': final List<Object?> entries,
    'nextCursor': final String? nextCursor,
  }) {
    return AgentActivityLog(
      entries: List.unmodifiable(entries.map(_entry)),
      peopleToday: people.toInt(),
      filesToday: files.toInt(),
      nextCursor: nextCursor,
    );
  }
  throw const FormatException('Invalid agent activity response.');
}

AgentActivityEntry _entry(Object? data) {
  if (data case {
    'activityId': final String id,
    'action': final String action,
    'outcome': final String outcome,
    'people': final num people,
    'at': final String at,
  }) {
    return AgentActivityEntry(
      id: id,
      action: action,
      outcome: AgentActivityOutcome.values.asNameMap()[outcome],
      people: people.toInt(),
      at: DateTime.parse(at),
    );
  }
  throw const FormatException('Invalid agent activity.');
}
