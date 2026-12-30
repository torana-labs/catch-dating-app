import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';

/// What the host decided in a sheet about one match or turn.
sealed class HostMatchesDecision {
  const HostMatchesDecision();
}

final class HostMatchesScored extends HostMatchesDecision {
  const HostMatchesScored(this.scores);
  final List<int> scores;
}

final class HostMatchesNoShow extends HostMatchesDecision {
  const HostMatchesNoShow(this.entry);
  final EventContestEntry entry;
}

final class HostMatchesReopened extends HostMatchesDecision {
  const HostMatchesReopened();
}

final class HostMatchesForgot extends HostMatchesDecision {
  const HostMatchesForgot(this.send);
  final EventContestUnsent send;
}

/// Ends the turn on stage without calling another.
final class HostMatchesTurnEnded extends HostMatchesDecision {
  const HostMatchesTurnEnded();
}

final class HostMatchesCalled extends HostMatchesDecision {
  const HostMatchesCalled({this.resourceUnitId});
  final String? resourceUnitId;
}

final class HostMatchesMoved extends HostMatchesDecision {
  const HostMatchesMoved({this.resourceUnitId, this.startsAt});
  final String? resourceUnitId;
  final DateTime? startsAt;
}

/// Swaps a turn with the one before or after it.
final class HostMatchesReordered extends HostMatchesDecision {
  const HostMatchesReordered({required this.later});
  final bool later;
}
