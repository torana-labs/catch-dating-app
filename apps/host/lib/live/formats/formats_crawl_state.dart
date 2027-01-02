import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_live/domain/live_plan_step_status.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Where the crawl board is: still reading, a night with no stops on its
/// route, running, or unable to read the guest list.
enum HostFormatsCrawlStatus { loading, noRoute, running, error }

/// One stop on the route and when the group gets there.
@immutable
class HostFormatsStop {
  const HostFormatsStop({
    required this.stop,
    required this.startsAt,
    this.changed = false,
    this.changedAddress,
  });

  /// The stop as tonight runs it: a changed stop carries its new title and
  /// no map pin.
  final EventItineraryItem stop;
  final DateTime startsAt;

  /// The host changed this stop on the night.
  final bool changed;

  /// A changed stop's new address, when it has one.
  final String? changedAddress;

  /// Where the stop is, as the move sheet and message name it.
  String? get address {
    final where = changed ? changedAddress : stop.location?.address;
    final trimmed = where?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// The line under its name: the address, or the place's name. A stop is
  /// often named after its place, which needs no second line.
  String? get place {
    final where = (address ?? stop.location?.name)?.trim();
    return where == stop.title.trim() ? null : where;
  }
}

/// One arrival group and how many of it are with the crawl.
@immutable
class HostFormatsCrawlGroup {
  const HostFormatsCrawlGroup({
    required this.label,
    required this.here,
    required this.total,
  });

  final String label;
  final int here;
  final int total;
}

/// Someone booked who has not joined the crawl yet.
@immutable
class HostFormatsMissing {
  const HostFormatsMissing({required this.name, this.group});

  final String name;
  final String? group;
}

/// Everything the crawl board shows, as plain values.
@immutable
class HostFormatsCrawlState {
  const HostFormatsCrawlState({
    required this.status,
    this.stops = const <HostFormatsStop>[],
    this.here = 0,
    this.booked = 0,
    this.groups = const <HostFormatsCrawlGroup>[],
    this.missing = const <HostFormatsMissing>[],
    this.host = '',
    this.liveControlRevision,
    this.error,
  });

  const HostFormatsCrawlState.loading()
    : this(status: HostFormatsCrawlStatus.loading);

  /// What the page's outlines are drawn from while it loads.
  static final sample = HostFormatsCrawlState(
    status: HostFormatsCrawlStatus.running,
    stops: [
      for (var index = 0; index < 4; index++)
        HostFormatsStop(
          stop: EventItineraryItem(
            id: 'loading-$index',
            kind: EventItineraryKind.values.first,
            offsetMinutes: 0,
            title: CatchSkeleton.sampleRecordTitle,
          ),
          startsAt: DateTime(2000, 1, 1, 12 + index),
        ),
    ],
    missing: [
      for (var index = 0; index < 3; index++)
        const HostFormatsMissing(name: CatchSkeleton.samplePersonName),
    ],
  );

  final HostFormatsCrawlStatus status;
  final List<HostFormatsStop> stops;

  /// Checked in at the door: with the crawl.
  final int here;
  final int booked;
  final List<HostFormatsCrawlGroup> groups;
  final List<HostFormatsMissing> missing;

  /// Who the group message comes from: the organiser.
  final String host;

  /// The plan's fence for a stop change; null when tonight has no plan, so
  /// stops cannot change.
  final int? liveControlRevision;
  final Object? error;

  bool get canChangeStops => liveControlRevision != null;

  /// The stop the group is at by the clock: the last one already reached,
  /// or -1 before the first.
  int currentIndex(DateTime now) {
    var current = -1;
    for (final (index, stop) in stops.indexed) {
      if (!now.isBefore(stop.startsAt)) current = index;
    }
    return current;
  }

  HostFormatsStop? nextStop(DateTime now) {
    final next = currentIndex(now) + 1;
    return next < stops.length ? stops[next] : null;
  }

  LivePlanStepStatus stopStatus(int index, DateTime now) {
    final current = currentIndex(now);
    return index < current
        ? LivePlanStepStatus.done
        : index == current
        ? LivePlanStepStatus.now
        : LivePlanStepStatus.next;
  }
}

/// When the group leaves for the next stop, as the move sheet offers it.
enum HostFormatsLeave { now, inTen, onTime }
