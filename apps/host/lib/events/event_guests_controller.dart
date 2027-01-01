import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/requests/request_sort_controller.dart';
import 'package:catch_pages/event/event_attendee_lookup_controller.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_guests_controller.g.dart';

/// Names and photos for guest accounts, keyed by their ids joined with
/// commas so the same set reads once.
@riverpod
Future<Map<String, (String, String?)>> hostEventGuestNames(
  Ref ref,
  String uids,
) async {
  final ids = uids.split(',').where((id) => id.isNotEmpty).toList();
  if (ids.isEmpty) return const {};
  final profiles = await ref
      .watch(eventAttendeeLookupProvider)
      .fetchProfiles(ids);
  return {
    for (final profile in profiles)
      profile.uid: (profile.name, profile.primaryPhotoThumbnailUrl),
  };
}

/// The guest lists, composed from the event, its attendees, its
/// participations (for the guests who asked) and the roster insight view,
/// all listeners.
@riverpod
HostEventGuestsState hostEventGuestsController(
  Ref ref,
  HostEventRequest request,
) {
  final eventValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventProvider(request.eventId)),
  );
  final attendeesValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(request.eventId)),
  );
  final participationsValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventParticipationsForEventProvider(request.eventId)),
  );
  final error =
      eventValue.error ?? attendeesValue.error ?? participationsValue.error;
  final event = eventValue.value;
  final attendees = attendeesValue.value;
  if (error != null && (event == null || attendees == null)) {
    return HostEventGuestsState(
      status: HostEventGuestsStatus.error,
      error: error,
    );
  }
  if (event == null || attendees == null) {
    return const HostEventGuestsState.loading();
  }
  final insightsValue = catchAsyncStateFromAsyncValue(
    ref.watch(hostEventRosterInsightsProvider(request.eventId)),
  );
  final insights = insightsValue.value;
  final insightById = insights?.byAttendeeId ?? const {};
  final participationByUid = <String, EventParticipation>{
    for (final participation
        in participationsValue.value ?? const <EventParticipation>[])
      participation.uid: participation,
  };
  HostEventGuest guest(EventAttendee attendee) => HostEventGuest(
    id: attendee.id,
    name: attendee.displayName,
    uid: attendee.linkedUid,
    insight: insightById[attendee.id],
    offered:
        switch (participationByUid[attendee.linkedUid]?.waitlistOfferStatus) {
          EventWaitlistOfferStatus.active ||
          EventWaitlistOfferStatus.accepted => true,
          _ => false,
        },
  );
  List<HostEventGuest> where(Set<EventAttendeeStatus> statuses) =>
      List<HostEventGuest>.unmodifiable(
        (attendees
                .where((attendee) => statuses.contains(attendee.status))
                .toList()
              ..sort((a, b) => a.searchName.compareTo(b.searchName)))
            .map(guest),
      );

  final attendeeByUid = <String, EventAttendee>{
    for (final attendee in attendees)
      if (attendee.linkedUid != null) attendee.linkedUid!: attendee,
  };
  final askedParticipations =
      (participationsValue.value ?? const <EventParticipation>[])
          .where(
            (participation) =>
                participation.hostApprovalStatus ==
                    EventJoinRequestStatus.pending &&
                participation.status != EventParticipationStatus.cancelled &&
                participation.status != EventParticipationStatus.deleted,
          )
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final askedUids = {
    for (final participation in askedParticipations) participation.uid,
  };
  final unnamed = [
    for (final participation in askedParticipations)
      if (!attendeeByUid.containsKey(participation.uid)) participation.uid,
  ]..sort();
  final namesValue = unnamed.isEmpty
      ? const CatchAsyncState.data(<String, (String, String?)>{})
      : catchAsyncStateFromAsyncValue(
          ref.watch(hostEventGuestNamesProvider(unnamed.join(','))),
        );
  final names = namesValue.value ?? const <String, (String, String?)>{};
  final moves = ref.watch(
    hostEventRequestSortControllerProvider(request.eventId),
  );
  final asked = [
    for (final participation in askedParticipations)
      if (attendeeByUid[participation.uid] case final attendee?)
        HostEventGuest(
          id: attendee.id,
          name: attendee.displayName,
          uid: participation.uid,
          insight: insightById[attendee.id],
          sortable: true,
          pile: moves.containsKey(participation.uid)
              ? moves[participation.uid]
              : hostRequestPile(attendee.requestPile),
        )
      else if (names[participation.uid] case (final name, final photo))
        HostEventGuest(
          id: participation.uid,
          name: name,
          uid: participation.uid,
          photoUrl: photo,
        ),
  ];

  return HostEventGuestsState(
    status: HostEventGuestsStatus.ready,
    event: event,
    // A guest whose name did not load is missing from Asked too.
    requests: (participationsValue.hasData ? namesValue : participationsValue)
        .whenData((_) {}),
    lists: {
      HostEventGuestList.booked: where({
        EventAttendeeStatus.registered,
        EventAttendeeStatus.checkedIn,
      }),
      HostEventGuestList.asked: List<HostEventGuest>.unmodifiable(asked),
      // Someone who asked waits for an answer, not for a place.
      HostEventGuestList.waitlist: [
        for (final guest in where({EventAttendeeStatus.waitlisted}))
          if (!askedUids.contains(guest.uid)) guest,
      ],
      HostEventGuestList.cancelled: where({EventAttendeeStatus.cancelled}),
    },
    firstTime: insights?.firstTimeCount,
    labels: HostEventGuestLabels.of(insights, failed: insightsValue.hasError),
  );
}

/// The commands that start this screen's reads again.
@riverpod
HostEventGuestsReadActions hostEventGuestsReadActions(Ref ref) =>
    HostEventGuestsReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostEventGuestsReadActions {
  HostEventGuestsReadActions(this._ref);

  final Ref _ref;

  /// Starts the guest reads again after one failed.
  void retryHostEventGuestsReads(HostEventRequest request) {
    _ref.invalidate(watchEventProvider(request.eventId));
    _ref.invalidate(watchEventAttendeesProvider(request.eventId));
    _ref.invalidate(watchEventParticipationsForEventProvider(request.eventId));
    _ref.invalidate(hostEventGuestNamesProvider);
    _ref.invalidate(hostEventRosterInsightsProvider(request.eventId));
  }
}
