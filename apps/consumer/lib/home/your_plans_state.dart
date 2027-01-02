import 'package:catch_consumer_app/calendar/sample_event_card.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:flutter/foundation.dart';

/// How many days the day strip shows: this week and next, Monday first.
const yourPlansStripDays = 14;

enum YourPlansStatus { loading, error, ready }

/// One day of the strip: whether anything is booked or saved on it, and
/// whether it has already gone.
@immutable
class YourPlansDay {
  const YourPlansDay({
    required this.date,
    this.booked = false,
    this.saved = false,
    this.past = false,
  });

  final DateTime date;
  final bool booked;
  final bool saved;
  final bool past;
}

/// The guest's nights out so far: how many, since when, and the formats
/// they went to most.
@immutable
class YourPlansNightsOut {
  const YourPlansNightsOut({
    required this.count,
    required this.since,
    required this.formats,
  });

  final int count;
  final DateTime since;

  /// Format labels with how many of each, most first.
  final List<({String label, int count})> formats;
}

/// Your plans: the next two weeks as a day strip (or a whole month), every
/// coming booking, what the guest saved but has not booked, the bookings
/// gone by, and their nights out so far.
@immutable
class YourPlansState {
  const YourPlansState._({
    required this.status,
    this.error,
    this.today,
    this.days = const <YourPlansDay>[],
    this.booked = const <GuestEventCard>[],
    this.saved = const <GuestEventCard>[],
    this.history = const <GuestEventCard>[],
    this.nightsOut,
  });

  const YourPlansState.loading() : this._(status: YourPlansStatus.loading);

  const YourPlansState.error(Object error)
    : this._(status: YourPlansStatus.error, error: error);

  const YourPlansState.ready({
    required DateTime today,
    required List<YourPlansDay> days,
    required List<GuestEventCard> booked,
    required List<GuestEventCard> saved,
    List<GuestEventCard> history = const <GuestEventCard>[],
    YourPlansNightsOut? nightsOut,
  }) : this._(
         status: YourPlansStatus.ready,
         today: today,
         days: days,
         booked: booked,
         saved: saved,
         history: history,
         nightsOut: nightsOut,
       );

  /// Two weeks with two bookings and a save, whose shape the page loads in.
  static final sample = buildYourPlansState(
    signedUp: [sampleEventCard(2), sampleEventCard(4)],
    savedCards: [sampleEventCard(6)],
    attended: null,
    now: DateTime(2030),
  );

  final YourPlansStatus status;
  final Object? error;

  /// The day the plans are read on; null until they are ready.
  final DateTime? today;
  final List<YourPlansDay> days;

  /// Every booking whose event is not over, soonest first.
  final List<GuestEventCard> booked;

  /// Saved events still to start that are not booked, soonest first.
  final List<GuestEventCard> saved;

  /// Bookings whose event is over, latest first: what a day gone by
  /// shows when it is picked.
  final List<GuestEventCard> history;

  /// Null until the guest has been to something, or while that read fails.
  final YourPlansNightsOut? nightsOut;

  /// The organizers behind the plans, for their names.
  Set<String> get organizerIds => {
    for (final event in booked) event.organizerId,
    for (final event in saved) event.organizerId,
    for (final event in history) event.organizerId,
  };

  /// Nothing booked, saved or gone to.
  bool get isEmpty => booked.isEmpty && saved.isEmpty && history.isEmpty;

  /// How many bookings still go ahead.
  int get bookedCount => booked.where((event) => !event.isCancelled).length;

  /// The soonest booking that still goes ahead.
  GuestEventCard? get next {
    for (final event in booked) {
      if (!event.isCancelled) return event;
    }
    return null;
  }

  /// [date] as a day of the strip or the month: its marks, and whether it
  /// has gone by with nothing to look back on.
  YourPlansDay dayFor(DateTime date) {
    final day = _day(date);
    final gone = today != null && day.isBefore(today!);
    final looksBack = history.any(
      (event) => _sameDay(event.localStartTime, day),
    );
    return YourPlansDay(
      date: day,
      past: gone && !looksBack,
      booked:
          looksBack ||
          booked.any((event) => _sameDay(event.localStartTime, day)),
      saved: saved.any((event) => _sameDay(event.localStartTime, day)),
    );
  }

  /// Every day of the weeks that hold [month], Monday first, so the grid
  /// starts and ends on whole weeks.
  List<YourPlansDay> monthDays(DateTime month) {
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month + 1, 0);
    final start = first.subtract(Duration(days: first.weekday - 1));
    final end = last.add(Duration(days: DateTime.sunday - last.weekday));
    return [
      for (
        var date = start;
        !date.isAfter(end);
        date = DateTime(date.year, date.month, date.day + 1)
      )
        dayFor(date),
    ];
  }
}

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool _over(GuestEventCard event, DateTime now) =>
    !(event.endTime ?? event.startTime).isAfter(now);

List<GuestEventCard> _soonestFirst(Iterable<GuestEventCard> events) =>
    events.toList()..sort((a, b) {
      final start = a.startTime.compareTo(b.startTime);
      return start != 0 ? start : a.eventId.compareTo(b.eventId);
    });

/// Builds Your plans from the three card lists; provider-free for tests.
YourPlansState buildYourPlansState({
  required List<GuestEventCard> signedUp,
  required List<GuestEventCard> savedCards,
  required List<GuestEventCard>? attended,
  required DateTime now,
}) {
  // A booking is a plan until its event ends, checked in or not.
  final booked = _soonestFirst(
    [...signedUp, ...?attended].where((event) => !_over(event, now)),
  );
  final bookedIds = {for (final event in signedUp) event.eventId};
  final saved = _soonestFirst(
    savedCards.where(
      (event) =>
          event.startTime.isAfter(now) && !bookedIds.contains(event.eventId),
    ),
  );
  final history = signedUp.where((event) => _over(event, now)).toList()
    ..sort((a, b) => b.startTime.compareTo(a.startTime));
  final today = _day(now);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final plans = YourPlansState.ready(
    today: today,
    days: const <YourPlansDay>[],
    booked: List.unmodifiable(booked),
    saved: List.unmodifiable(saved),
    history: List.unmodifiable(history),
    nightsOut: attended == null ? null : _nightsOut(attended),
  );
  return YourPlansState.ready(
    today: today,
    days: List.unmodifiable([
      for (var offset = 0; offset < yourPlansStripDays; offset += 1)
        plans.dayFor(DateTime(monday.year, monday.month, monday.day + offset)),
    ]),
    booked: plans.booked,
    saved: plans.saved,
    history: plans.history,
    nightsOut: plans.nightsOut,
  );
}

YourPlansNightsOut? _nightsOut(List<GuestEventCard> attended) {
  if (attended.isEmpty) return null;
  final counts = <String, int>{};
  var since = attended.first.localStartTime;
  for (final event in attended) {
    final label = event.eventFormat.label;
    counts[label] = (counts[label] ?? 0) + 1;
    if (event.startTime.isBefore(since)) since = event.localStartTime;
  }
  final formats =
      [
        for (final entry in counts.entries)
          (label: entry.key, count: entry.value),
      ]..sort((a, b) {
        final count = b.count.compareTo(a.count);
        return count != 0 ? count : a.label.compareTo(b.label);
      });
  return YourPlansNightsOut(
    count: attended.length,
    since: since,
    formats: List.unmodifiable(formats),
  );
}
