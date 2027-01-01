import 'package:catch_host_app/live/assistance/event_assistance_membership_provider.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Where pace pods are: still reading, a run with no pods on its route,
/// ready, or unable to read the guest list.
enum HostFormatsPodsStatus { loading, noPods, ready, error }

/// One pace pod and the runners in it.
@immutable
class HostFormatsPod {
  const HostFormatsPod({
    required this.id,
    required this.label,
    required this.runners,
    this.paceSecondsPerKm,
  });

  final String id;
  final String label;
  final List<String> runners;

  /// The pod's target pace; null when the route gives none.
  final int? paceSecondsPerKm;
}

/// A runner booked with no pod yet, and the membership review a move
/// needs.
@immutable
class HostFormatsUnplaced {
  const HostFormatsUnplaced({
    required this.attendeeId,
    required this.name,
    this.movable = false,
    this.review,
  });

  final String attendeeId;
  final String name;

  /// The runner's membership allows a placement now.
  final bool movable;

  /// The runner's membership as last read, which a move submits against;
  /// null only in previews.
  final EventAssistanceMembershipSession? review;
}

/// Everything pace pods show, as plain values.
@immutable
class HostFormatsPodsState {
  const HostFormatsPodsState({
    required this.status,
    this.pods = const <HostFormatsPod>[],
    this.unplaced = const <HostFormatsUnplaced>[],
    this.runners = 0,
    this.checking = false,
    this.podsError,
    this.error,
  });

  const HostFormatsPodsState.loading()
    : this(status: HostFormatsPodsStatus.loading);

  /// What the page's outlines are drawn from while it loads.
  static final sample = HostFormatsPodsState(
    status: HostFormatsPodsStatus.ready,
    pods: [
      for (var index = 1; index <= 3; index++)
        HostFormatsPod(
          id: 'loading-$index',
          label: CatchSkeleton.sampleRecordTitle,
          runners: List.filled(4, CatchSkeleton.samplePersonName),
        ),
    ],
  );

  final HostFormatsPodsStatus status;
  final List<HostFormatsPod> pods;
  final List<HostFormatsUnplaced> unplaced;

  /// Everyone booked to run.
  final int runners;

  /// Some runners' pods are still being read, so the lists may grow.
  final bool checking;

  /// A runner's pod could not be read; the pods say so with Try again.
  final Object? podsError;
  final Object? error;

  /// The pod with the fewest runners: where someone with no pace goes.
  HostFormatsPod? get smallest {
    HostFormatsPod? best;
    for (final pod in pods) {
      if (best == null || pod.runners.length < best.runners.length) best = pod;
    }
    return best;
  }
}
