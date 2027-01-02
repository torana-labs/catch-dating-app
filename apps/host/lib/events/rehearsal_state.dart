import 'package:catch_formats/domain/event_success_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// Where the rehearsal screen is: reading, practising, ended, or unable to
/// read the rehearsal.
enum HostRehearsalStatus { loading, running, ended, missing, error }

/// One step of the rehearsed plan and where it stands.
@immutable
class HostRehearsalStep {
  const HostRehearsalStep({required this.step, required this.status});

  final EventRunOfShowStep step;
  final CatchSectionStepStatus status;
}

/// Everything the rehearsal screen shows, as plain values.
@immutable
class HostRehearsalState {
  const HostRehearsalState({
    required this.status,
    this.title,
    this.guests = 0,
    this.steps = const <HostRehearsalStep>[],
    this.error,
  });

  const HostRehearsalState.loading()
    : this(status: HostRehearsalStatus.loading);

  final HostRehearsalStatus status;

  /// The rehearsed event's name.
  final String? title;

  /// The made-up guests in this rehearsal.
  final int guests;
  final List<HostRehearsalStep> steps;
  final Object? error;
}
