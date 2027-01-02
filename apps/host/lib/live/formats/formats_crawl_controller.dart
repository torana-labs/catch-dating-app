import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_host_app/live/formats/formats_crawl_state.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'formats_crawl_controller.g.dart';

/// The crawl board, composed from the event's route, the plan listener
/// (stops changed on the night) and the guest list listener: who is with
/// the crawl (checked in), the arrival groups and who has not joined yet.
/// Nothing polls.
@riverpod
HostFormatsCrawlState hostFormatsCrawlController(
  Ref ref,
  Organizer organizer,
  Event event,
) {
  // The guest list is the board. The plan holds tonight's stop changes: a
  // plan not read yet, or none, leaves the route as published, but one that
  // failed fails the board rather than showing stops that may have moved.
  final attendeesRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(event.id)),
  );
  final planRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  );
  for (final read in <CatchAsyncState<Object?>>[attendeesRead, planRead]) {
    if (read.hasError) {
      return HostFormatsCrawlState(
        status: HostFormatsCrawlStatus.error,
        error: read.error,
      );
    }
  }
  final attendees = attendeesRead.value;
  if (attendees == null) return const HostFormatsCrawlState.loading();
  final plan = planRead.value;
  return hostFormatsCrawlState(
    event: event,
    host: organizer.name,
    attendees: attendees,
    plan: plan,
  );
}

/// The crawl board from the route and the guest list.
HostFormatsCrawlState hostFormatsCrawlState({
  required Event event,
  required String host,
  required List<EventAttendee> attendees,
  EventSuccessPlan? plan,
}) {
  final changes = {
    for (final change
        in plan?.crawlStopChanges ?? const <EventSuccessCrawlStopChange>[])
      change.stopId: change,
  };
  final located = event.itinerary.where((item) => item.location != null);
  final route = (located.isNotEmpty ? located : event.itinerary)
      .where((item) => item.kind != EventItineraryKind.finish)
      .toList();
  if (route.isEmpty) {
    return const HostFormatsCrawlState(status: HostFormatsCrawlStatus.noRoute);
  }
  final stops = [
    for (final stop in route)
      if (changes[stop.id] case final change?)
        HostFormatsStop(
          stop: stop.copyWith(title: change.title, location: null),
          startsAt: event.localStartTime.add(
            Duration(minutes: stop.offsetMinutes),
          ),
          changed: true,
          changedAddress: change.address,
        )
      else
        HostFormatsStop(
          stop: stop,
          startsAt: event.localStartTime.add(
            Duration(minutes: stop.offsetMinutes),
          ),
        ),
  ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  // Booked: registered or already checked in.
  final coming = attendees
      .where(
        (a) =>
            a.status == EventAttendeeStatus.registered ||
            a.status == EventAttendeeStatus.checkedIn,
      )
      .toList();
  final groups = <String, ({int here, int total})>{};
  for (final attendee in coming) {
    final label = attendee.arrivalGroup?.trim();
    if (label == null || label.isEmpty) continue;
    final current = groups[label] ?? (here: 0, total: 0);
    groups[label] = (
      here: current.here + (attendee.isCheckedIn ? 1 : 0),
      total: current.total + 1,
    );
  }
  final missing =
      coming
          .where((a) => !a.isCheckedIn)
          .map(
            (a) => HostFormatsMissing(
              name: a.displayName,
              group: a.arrivalGroup?.trim(),
            ),
          )
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
  final labels = groups.keys.toList()..sort();
  return HostFormatsCrawlState(
    status: HostFormatsCrawlStatus.running,
    stops: List.unmodifiable(stops),
    here: coming.where((a) => a.isCheckedIn).length,
    booked: coming.length,
    groups: List.unmodifiable([
      for (final label in labels)
        HostFormatsCrawlGroup(
          label: label,
          here: groups[label]!.here,
          total: groups[label]!.total,
        ),
    ]),
    missing: List.unmodifiable(missing),
    host: host,
    liveControlRevision: plan?.liveControlRevision,
  );
}
