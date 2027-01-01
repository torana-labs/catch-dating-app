import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Where team mixing is: still reading, no saved plan, running, or unable
/// to read the plan.
enum HostFormatsMixStatus { loading, noPlan, running, error }

/// One new table and who sits at it.
@immutable
class HostFormatsTable {
  const HostFormatsTable({required this.label, required this.people});

  final String label;
  final List<String> people;
}

/// Everything team mixing shows, as plain values.
@immutable
class HostFormatsMixState {
  const HostFormatsMixState({
    required this.status,
    this.plan,
    this.stepIndex = 0,
    this.steps = 0,
    this.stepStartsAt,
    this.tables = const <HostFormatsTable>[],
    this.revealRoundIndex = 0,
    this.countingDown = false,
    this.revealed = false,
    this.roundsLeft = true,
    this.countdownSeconds = 10,
    this.openers = true,
    this.editable = const <EventSuccessAssignment>[],
    this.compatibility = false,
    this.waiting = false,
    this.forContests = false,
    this.error,
  });

  const HostFormatsMixState.loading()
    : this(status: HostFormatsMixStatus.loading);

  /// What the page's outlines are drawn from while it loads.
  static final sample = HostFormatsMixState(
    status: HostFormatsMixStatus.running,
    tables: [
      for (var index = 1; index <= 4; index++)
        HostFormatsTable(
          label: '${CatchSkeleton.sampleRecordTitle} $index',
          people: List.filled(4, CatchSkeleton.samplePersonName),
        ),
    ],
  );

  final HostFormatsMixStatus status;

  /// The saved plan: the reveal fence and the first-hello switch write
  /// back to it.
  final EventSuccessPlan? plan;

  /// Where tonight is in the run of show.
  final int stepIndex;
  final int steps;
  final DateTime? stepStartsAt;
  final List<HostFormatsTable> tables;

  /// The round the reveal shows next.
  final int revealRoundIndex;

  /// Phones are counting down to the new tables now.
  final bool countingDown;

  /// The new tables are already on every phone.
  final bool revealed;

  /// A reveal is still to come, so phones can count down to it.
  final bool roundsLeft;
  final int countdownSeconds;

  /// A first hello shows on every phone.
  final bool openers;

  /// Tonight's table assignments a host can move people between: those of
  /// guests who have not opted out of tables.
  final List<EventSuccessAssignment> editable;

  /// The night asks the compatibility questions.
  final bool compatibility;

  /// The tables shown here are the host's own draft: guests don't see them
  /// until the host shows them.
  final bool waiting;

  /// The event has matches or stage turns, so the groups are who plays, made
  /// once and never mixed again at half-time.
  final bool forContests;
  final Object? error;

  /// Phones count down to new tables, but not to who plays for whom.
  bool get countsDown => roundsLeft && !forContests;

  /// Guests have yet to see what is here.
  bool get canShow => waiting || (countsDown && !revealed);

  /// Everyone with a seat at a new table.
  int get seated => tables.fold(0, (sum, table) => sum + table.people.length);
}
