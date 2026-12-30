import 'package:catch_bookings/domain/viewer_event_availability.dart';
import 'package:catch_consumer_app/explore/explore_discovery_window_controller.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';

/// What Explore lists for the selected city, window and format: Catch
/// events and events hosted elsewhere, both in start order.
class ExploreFeedViewModel {
  const ExploreFeedViewModel({
    required this.items,
    this.externalItems = const <ExploreExternalEventItem>[],
    this.isExhaustive = true,
    this.isLoadingMore = false,
    this.windowRequest,
    this.searchPending = false,
    this.searchError,
  });

  final List<ExploreEventItem> items;
  final List<ExploreExternalEventItem> externalItems;
  final bool isExhaustive;
  final bool isLoadingMore;
  final ExploreDiscoveryWindowRequest? windowRequest;

  /// Whether the full search is still on its way. Until it is in, the lists
  /// hold only what the events already read say about the query, so an empty
  /// list is not an answer yet.
  final bool searchPending;

  /// Why the full search failed, when it did.
  final Object? searchError;

  bool get isEmpty => items.isEmpty && externalItems.isEmpty;
  int get count => items.length + externalItems.length;
  bool get hasMore => !isExhaustive;
}

/// The organizer an Explore card or filter reads, built from the summary the
/// event carries (copied from its public organizer by the Functions triggers),
/// so nothing looks the organizer up by id. Only the summary's fields are
/// filled, with no description, creation time or contact details. Null while
/// the event has no summary; Explore treats that as a hidden organizer.
Organizer? exploreOrganizerOf(Event event) {
  final summary = event.organizerSummary;
  if (summary == null) return null;
  return Organizer(
    id: event.organizerId,
    synthetic: summary.synthetic,
    name: summary.name,
    description: '',
    location: summary.location,
    area: summary.area,
    hostName: summary.hostName,
    tags: summary.tags,
    rating: summary.rating,
    status: OrganizerLifecycleStatus.values.byName(summary.status.name),
    archived: summary.archived,
    appVisibility: OrganizerAppVisibility.values.byName(
      summary.appVisibility.name,
    ),
    createdAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  );
}

class ExploreEventItem {
  const ExploreEventItem({
    required this.event,
    required this.organizer,
    this.availability,
    this._status,
    this.distanceFromUserKm,
    this.isJoinedOrganizerMember = false,
  });

  final Event event;
  final Organizer organizer;
  final ViewerEventAvailability? availability;

  /// Compatibility override for tests and legacy callers that still construct
  /// Explore items directly. New production paths should pass [availability].
  final EventTileStatus? _status;
  final double? distanceFromUserKm;
  final bool isJoinedOrganizerMember;

  EventTileStatus get status =>
      _status ??
      _statusForAvailability(
        availability,
        isJoinedOrganizerMember: isJoinedOrganizerMember,
      );
}

class ExploreExternalEventItem {
  const ExploreExternalEventItem({
    required this.event,
    this.distanceFromUserKm,
  });

  final ExternalEvent event;
  final double? distanceFromUserKm;
}

EventTileStatus _statusForAvailability(
  ViewerEventAvailability? availability, {
  required bool isJoinedOrganizerMember,
}) {
  return switch (availability?.status) {
    ViewerEventAvailabilityStatus.joined => EventTileStatus.joined,
    ViewerEventAvailabilityStatus.saved => EventTileStatus.saved,
    ViewerEventAvailabilityStatus.hosted => EventTileStatus.hosted,
    ViewerEventAvailabilityStatus.waitlisted => EventTileStatus.waitlisted,
    ViewerEventAvailabilityStatus.attended => EventTileStatus.attended,
    ViewerEventAvailabilityStatus.waitlistAvailable ||
    ViewerEventAvailabilityStatus.full => EventTileStatus.full,
    ViewerEventAvailabilityStatus.fullForViewer ||
    ViewerEventAvailabilityStatus.inviteRequired ||
    ViewerEventAvailabilityStatus.membershipRequired ||
    ViewerEventAvailabilityStatus.profileRequired ||
    ViewerEventAvailabilityStatus.ageRestricted => EventTileStatus.ineligible,
    ViewerEventAvailabilityStatus.past => EventTileStatus.past,
    ViewerEventAvailabilityStatus.cancelled => EventTileStatus.cancelled,
    ViewerEventAvailabilityStatus.approvedToBook ||
    ViewerEventAvailabilityStatus.requestRequired ||
    ViewerEventAvailabilityStatus.runPreferencesRequired ||
    ViewerEventAvailabilityStatus.open ||
    null =>
      isJoinedOrganizerMember
          ? EventTileStatus.recommended
          : EventTileStatus.open,
  };
}
