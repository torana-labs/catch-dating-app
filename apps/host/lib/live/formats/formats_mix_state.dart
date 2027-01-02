import 'package:catch_formats/formats.dart';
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
    this.editable = const <EventSuccessAssignment>[],
    this.compatibility = false,
    this.waiting = false,
    this.forContests = false,
    this.friends = EventSuccessArrivalGroupPolicy.ignore,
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

  /// The saved plan, whose revision fences every change here.
  final EventSuccessPlan? plan;

  /// Where tonight is in the run of show.
  final int stepIndex;
  final int steps;
  final DateTime? stepStartsAt;
  final List<HostFormatsTable> tables;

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

  /// Where friends who booked together land.
  final EventSuccessArrivalGroupPolicy friends;
  final Object? error;

  /// Everyone with a seat at a new table.
  int get seated => tables.fold(0, (sum, table) => sum + table.people.length);
}
