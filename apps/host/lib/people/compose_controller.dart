import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_participation_roster.dart';
import 'package:catch_events/data/event_callable_responses.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'compose_controller.g.dart';

/// Which organizer is writing, the event asked for (if any), and now.
@immutable
class HostComposeRequest {
  const HostComposeRequest({
    required this.organizerId,
    required this.now,
    this.eventId,
  });

  final String organizerId;
  final String? eventId;
  final DateTime now;

  @override
  bool operator ==(Object other) =>
      other is HostComposeRequest &&
      other.organizerId == organizerId &&
      other.eventId == eventId &&
      other.now == now;

  @override
  int get hashCode => Object.hash(organizerId, eventId, now);
}

/// The compose screen, composed from the organizer's events listener and
/// the chosen event's participations listener.
@riverpod
HostComposeState hostComposeController(Ref ref, HostComposeRequest request) {
  final read = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventsForOrganizerProvider(request.organizerId)),
  );
  final all = read.value;
  if (all == null) {
    return read.hasError
        ? HostComposeState(status: HostComposeStatus.error, error: read.error)
        : const HostComposeState.loading();
  }
  final upcoming = [
    for (final event in all)
      if (!event.isCancelled && event.endTime.isAfter(request.now)) event,
  ]..sort((a, b) => a.startTime.compareTo(b.startTime));
  final Event? event = request.eventId == null
      ? upcoming.firstOrNull
      : all.where((event) => event.id == request.eventId).firstOrNull;
  if (event == null) {
    return HostComposeState(
      status: HostComposeStatus.noEvent,
      events: upcoming,
    );
  }
  final people = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventParticipationsForEventProvider(event.id)),
  );
  final participations = people.value;
  // Until these arrive nobody knows who the message would reach.
  if (participations == null) {
    return people.hasError
        ? HostComposeState(status: HostComposeStatus.error, error: people.error)
        : const HostComposeState.loading();
  }
  final roster = EventParticipationRoster.fromParticipations(participations);
  return HostComposeState(
    status: HostComposeStatus.ready,
    events: upcoming,
    event: event,
    booked: roster.bookedCount,
    waitlisted: roster.waitlistedCount,
  );
}

/// One message to an event's booked guests, waitlist or both, idempotent by
/// its request id: reviewed first from the compose screen, or sent at once
/// from a running crawl.
@riverpod
HostComposeCommands hostComposeCommands(Ref ref) =>
    HostComposeCommands(ref.watch(eventRepositoryProvider));

class HostComposeCommands {
  const HostComposeCommands(this._events);

  static final sendMutation = Mutation<SendEventBroadcastCallableResponse>();

  static final reviewMutation = Mutation<EventUpdateReview>();
  static final sendReviewedMutation = Mutation<EventUpdateReview>();

  final EventRepository _events;

  String newRequestId() => _events.generateBroadcastRequestId();

  Future<SendEventBroadcastCallableResponse> send({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
  }) => _events.sendEventBroadcast(
    requestId: requestId,
    eventId: eventId,
    audience: _broadcastAudience(audience),
    body: body,
  );

  /// Who the message would reach and its exact words; sends nothing.
  Future<EventUpdateReview> review({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
  }) => _events.previewEventUpdate(
    requestId: requestId,
    eventId: eventId,
    audience: _broadcastAudience(audience),
    body: body,
  );

  /// Sends what the host read in [review].
  Future<EventUpdateReview> sendReviewed({
    required String requestId,
    required String eventId,
    required HostComposeAudience audience,
    required String body,
    required EventUpdateReview review,
  }) => _events.sendReviewedEventUpdate(
    requestId: requestId,
    eventId: eventId,
    audience: _broadcastAudience(audience),
    body: body,
    previewHash: review.previewHash,
  );

  EventBroadcastAudience _broadcastAudience(HostComposeAudience audience) =>
      switch (audience) {
        HostComposeAudience.booked => EventBroadcastAudience.booked,
        HostComposeAudience.waitlist => EventBroadcastAudience.prospective,
        HostComposeAudience.everyone => EventBroadcastAudience.everyone,
      };
}

/// The commands that start this screen's reads again.
@riverpod
HostComposeReadActions hostComposeReadActions(Ref ref) =>
    HostComposeReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostComposeReadActions {
  HostComposeReadActions(this._ref);

  final Ref _ref;

  /// Runs the reads that failed with [error] again.
  void retryHostComposeReads(Object error) =>
      readsThatFailedWith(error).forEach(_ref.invalidate);
}
