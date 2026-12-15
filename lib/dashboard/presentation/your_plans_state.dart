import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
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

/// Your plans: the next two weeks as a day strip, every coming booking,
/// what the guest saved but has not booked, and their nights out so far.
@immutable
class YourPlansState {
  const YourPlansState._({
    required this.status,
    this.error,
    this.days = const <YourPlansDay>[],
    this.booked = const <GuestEventCard>[],
    this.saved = const <GuestEventCard>[],
    this.nightsOut,
  });

  const YourPlansState.loading() : this._(status: YourPlansStatus.loading);

  const YourPlansState.error(Object error)
    : this._(status: YourPlansStatus.error, error: error);

  const YourPlansState.ready({
    required List<YourPlansDay> days,
    required List<GuestEventCard> booked,
    required List<GuestEventCard> saved,
    YourPlansNightsOut? nightsOut,
  }) : this._(
         status: YourPlansStatus.ready,
         days: days,
         booked: booked,
         saved: saved,
         nightsOut: nightsOut,
       );

  final YourPlansStatus status;
  final Object? error;
  final List<YourPlansDay> days;

  /// Every booking still to start, soonest first.
  final List<GuestEventCard> booked;

  /// Saved events still to start that are not booked, soonest first.
  final List<GuestEventCard> saved;

  /// Null until the guest has been to something, or while that read fails.
  final YourPlansNightsOut? nightsOut;

  /// The organizers behind the coming plans, for their names.
  Set<String> get organizerIds => {
    for (final event in booked) event.organizerId,
    for (final event in saved) event.organizerId,
  };
}

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

List<GuestEventCard> _coming(Iterable<GuestEventCard> events, DateTime now) =>
    events.where((event) => event.startTime.isAfter(now)).toList()
      ..sort((a, b) {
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
  final booked = _coming(signedUp, now);
  final bookedIds = {for (final event in signedUp) event.eventId};
  final saved = _coming(
    savedCards.where((event) => !bookedIds.contains(event.eventId)),
    now,
  );
  final today = _day(now);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final days = [
    for (var offset = 0; offset < yourPlansStripDays; offset += 1)
      () {
        final date = DateTime(monday.year, monday.month, monday.day + offset);
        return YourPlansDay(
          date: date,
          past: date.isBefore(today),
          booked: booked.any((event) => _sameDay(event.localStartTime, date)),
          saved: saved.any((event) => _sameDay(event.localStartTime, date)),
        );
      }(),
  ];
  return YourPlansState.ready(
    days: List.unmodifiable(days),
    booked: List.unmodifiable(booked),
    saved: List.unmodifiable(saved),
    nightsOut: attended == null ? null : _nightsOut(attended),
  );
}

YourPlansNightsOut? _nightsOut(List<GuestEventCard> attended) {
  if (attended.isEmpty) return null;
  final counts = <String, int>{};
  var since = attended.first.startTime;
  for (final event in attended) {
    final label = event.eventFormat.label;
    counts[label] = (counts[label] ?? 0) + 1;
    if (event.startTime.isBefore(since)) since = event.startTime;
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
