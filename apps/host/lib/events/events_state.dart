import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_host_app/events/event_sample.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter/foundation.dart';

/// Where the Events tab is: still reading the coming events, showing them,
/// or unable to read them.
enum HostEventsStatus { loading, ready, error }

/// The two views the Events screen switches between, named in links as
/// `view`. Drafts sit in Upcoming.
enum HostEventsView { upcoming, past }

/// The view a link names; Upcoming when it names none or an unknown one.
HostEventsView hostEventsViewFromName(String? name) =>
    HostEventsView.values.firstWhere(
      (view) => view.name == name,
      orElse: () => HostEventsView.upcoming,
    );

/// One line of the coming list: an event of its own, or a program's function
/// on its own date.
@immutable
sealed class HostEventsEntry {
  const HostEventsEntry();

  /// On the clock where it takes place.
  DateTime get startsAt;
  DateTime get endsAt;

  /// [now] on that same clock.
  DateTime clock(DateTime now) => now;
}

class HostEventsEventEntry extends HostEventsEntry {
  const HostEventsEventEntry(this.event);

  final Event event;

  @override
  DateTime get startsAt => event.localStartTime;

  @override
  DateTime get endsAt => event.localEndTime;

  @override
  DateTime clock(DateTime now) => event.localTime(now);
}

class HostEventsFunctionEntry extends HostEventsEntry {
  const HostEventsFunctionEntry({
    required this.program,
    required this.function,
  });

  final OrganizerProgramListRow program;
  final OrganizerFunctionDetail function;

  @override
  DateTime get startsAt => function.startsAt;

  @override
  DateTime get endsAt => function.endsAt;
}

/// What is coming in one month after this week, for a "Later in" group.
@immutable
class HostEventsMonth {
  const HostEventsMonth({required this.month, required this.entries});

  /// The first day of the month.
  final DateTime month;
  final List<HostEventsEntry> entries;
}

/// Everything the Events tab shows, as plain values.
@immutable
class HostEventsState {
  const HostEventsState({
    required this.status,
    this.upcoming = const <Event>[],
    this.drafts = const <PrivateEventSetupInventoryItem>[],
    this.phoneDrafts = const <EventDraft>[],
    this.past = const <Event>[],
    this.programs,
    this.historyLoading = false,
    this.historyFailed = false,
    this.draftsFailed = false,
    this.pastHasMore = false,
    this.pastLoadingMore = false,
    this.pastLoadMoreFailed = false,
    this.error,
  });

  const HostEventsState.loading() : this(status: HostEventsStatus.loading);

  /// An event today and two this week, and as many that are over, drawn grey
  /// while the real ones load.
  factory HostEventsState.sampleAt(DateTime now) => HostEventsState(
    status: HostEventsStatus.ready,
    upcoming: [
      for (final days in const [0, 2, 4])
        sampleHostEvent(DateTime(now.year, now.month, now.day + days, 23)),
    ],
    past: [
      for (final days in const [3, 5, 9])
        sampleHostEvent(DateTime(now.year, now.month, now.day - days, 19)),
    ],
  );

  final HostEventsStatus status;

  /// Published events that have not ended, the soonest ending first.
  final List<Event> upcoming;

  /// Events still being set up and not published yet.
  final List<PrivateEventSetupInventoryItem> drafts;

  /// Events started on this phone that are not saved for the team yet, the
  /// last one touched first.
  final List<EventDraft> phoneDrafts;

  /// Events that have ended or were cancelled, the latest first.
  final List<Event> past;

  /// The organizer's programs, archived ones left out; null until they are
  /// read, which is not the same as having none.
  final List<OrganizerProgramListRow>? programs;

  /// Past events are still being read.
  final bool historyLoading;

  /// Past events could not be read.
  final bool historyFailed;

  /// Drafts could not be read, so none listed is not none.
  final bool draftsFailed;

  /// Older events follow the ones in [past].
  final bool pastHasMore;

  /// The next older events are being read.
  final bool pastLoadingMore;

  /// The next older events could not be read; the ones in [past] stay.
  final bool pastLoadMoreFailed;
  final Object? error;

  /// How many events a view lists. A program is not one itself: on Upcoming
  /// its functions are. Drafts are not counted, as nobody can book them yet.
  int countFor(HostEventsView tab, DateTime now) => switch (tab) {
    HostEventsView.upcoming => coming(now).length,
    HostEventsView.past => past.length + pastPrograms(now).length,
  };

  /// The programs still to finish, the soonest first.
  List<OrganizerProgramListRow> currentPrograms(DateTime now) => [
    for (final program in programs ?? const <OrganizerProgramListRow>[])
      if (!program.isOver(now)) program,
  ]..sort((a, b) => _startOf(a).compareTo(_startOf(b)));

  /// The programs whose last day has passed, the latest first.
  List<OrganizerProgramListRow> pastPrograms(DateTime now) => [
    for (final program in programs ?? const <OrganizerProgramListRow>[])
      if (program.isOver(now)) program,
  ]..sort((a, b) => _startOf(b).compareTo(_startOf(a)));

  /// Every coming event and every function still to end, the soonest first.
  List<HostEventsEntry> coming(DateTime now) => [
    for (final event in upcoming) HostEventsEventEntry(event),
    for (final program in currentPrograms(now))
      for (final function in program.functions)
        if (function.status != ProgramFunctionStatus.cancelled &&
            function.endsAt.isAfter(now))
          HostEventsFunctionEntry(program: program, function: function),
  ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  /// Everything running now or starting today.
  List<HostEventsEntry> tonight(DateTime now) => [
    for (final entry in coming(now))
      if (_isTonight(entry, now)) entry,
  ];

  /// What starts in the seven days after today.
  List<HostEventsEntry> thisWeek(DateTime now) {
    final weekEnd = _weekEnd(now);
    return [
      for (final entry in coming(now))
        if (!_isTonight(entry, now) && entry.startsAt.isBefore(weekEnd)) entry,
    ];
  }

  /// What starts after this week, grouped by month.
  List<HostEventsMonth> later(DateTime now) {
    final weekEnd = _weekEnd(now);
    final groups = <DateTime, List<HostEventsEntry>>{};
    for (final entry in coming(now)) {
      final start = entry.startsAt;
      if (start.isBefore(weekEnd)) continue;
      (groups[DateTime(start.year, start.month)] ??= []).add(entry);
    }
    return [
      for (final group in groups.entries)
        HostEventsMonth(month: group.key, entries: group.value),
    ];
  }

  static bool _isTonight(HostEventsEntry entry, DateTime now) =>
      _sameDay(entry.startsAt, entry.clock(now)) ||
      (!entry.startsAt.isAfter(now) && entry.endsAt.isAfter(now));

  static DateTime _weekEnd(DateTime now) =>
      DateTime(now.year, now.month, now.day + 8);

  static DateTime _startOf(OrganizerProgramListRow program) =>
      program.startsAt ?? DateTime(0);
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
