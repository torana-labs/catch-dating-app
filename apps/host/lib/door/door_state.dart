import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Which guests the door shows: still to come, in, waiting, or asking.
enum DoorFilter { arriving, checkedIn, waitlist, asked }

/// Where the door is: reading the guest list, showing it, or unable to read
/// it.
enum DoorStatus { loading, content, error }

extension on DoorFilter {
  HostDoorGuestStatus get guestStatus => switch (this) {
    DoorFilter.arriving => HostDoorGuestStatus.arriving,
    DoorFilter.checkedIn => HostDoorGuestStatus.checkedIn,
    DoorFilter.waitlist => HostDoorGuestStatus.waitlist,
    DoorFilter.asked => HostDoorGuestStatus.asked,
  };
}

/// Who a phone from the staff work list is at the door.
enum DoorRole { manager, staff }

/// What this phone may do at the door. An organizer manager does
/// everything; event staff do what their grant allows. The server checks
/// every command again, so this only hides what would be refused.
@immutable
class DoorAccess {
  const DoorAccess({
    this.checkIn = true,
    this.reviewClaims = true,
    this.manage = true,
    this.role,
    this.until,
  });

  /// Check in, undo and scan tickets.
  final bool checkIn;

  /// Approve or reject web guests asking to be matched to a name.
  final bool reviewClaims;

  /// Walk-ins, letting in, offering places and the guest labels from the
  /// organizer audience: the part of the door only managers have.
  final bool manage;

  /// Who this phone is at the door when it came through the staff work
  /// list; null on the door a host opens from the event, which shows no
  /// access line.
  final DoorRole? role;

  /// When an event staff grant ends; null for a manager.
  final DateTime? until;
}

/// Where a guest at the door sends a transfer: the organizer's own address
/// on one method, as saved in Event defaults.
@immutable
class DoorPayee {
  const DoorPayee({
    required this.rail,
    required this.payee,
    required this.payeeName,
    required this.note,
  });

  final CatalogTransferRail rail;
  final String payee;

  /// The organizer's name, which the guest's app shows beside [payee].
  final String payeeName;

  /// What the payment is for, such as the event's name.
  final String note;
}

/// Something at the door that did not go through, and the guest it was for.
/// [title] says what it was where no guest on the list does.
typedef DoorFailure = ({Object error, String? attendeeId, String? title});

/// Everything the door body shows, as plain values.
@immutable
class DoorState {
  const DoorState({
    required this.status,
    this.event,
    this.guests = const <HostDoorGuest>[],
    this.filter = DoorFilter.arriving,
    this.query = '',
    this.label = HostRosterInsightFilter.all,
    this.needsReview = 0,
    this.scannedAttendeeId,
    this.team = const <String>[],
    this.requests = const CatchAsyncState.data(null),
    this.error,
    this.stackTrace,
  });

  const DoorState.loading() : this(status: DoorStatus.loading);

  /// What the page's outlines are drawn from while it loads.
  static final sample = DoorState(
    status: DoorStatus.content,
    guests: [
      for (var index = 0; index < 7; index++)
        HostDoorGuest(
          attendeeId: 'loading-$index',
          name: CatchSkeleton.samplePersonName,
          status: HostDoorGuestStatus.arriving,
        ),
    ],
  );

  final DoorStatus status;

  /// Tonight's event, once its listener has delivered it.
  final Event? event;

  /// Every guest at the door, in door order.
  final List<HostDoorGuest> guests;
  final DoorFilter filter;

  /// The search over the loaded guests.
  final String query;

  /// The one label the list is narrowed to.
  final HostRosterInsightFilter label;

  /// Attendance changes on this phone the server refused; the host looks
  /// at them before they are dropped.
  final int needsReview;

  /// The guest the last scanned ticket checked in.
  final String? scannedAttendeeId;

  /// The names of the other managers and staff on the door now, from the
  /// presence listener.
  final List<String> team;

  /// The read of who is waiting and who asked to join. Until it answers, or
  /// when it fails, those two lists say so instead of looking empty.
  final CatchAsyncState<void> requests;

  /// Whether [filter] shows guests that come from [requests].
  bool get filtersRequests =>
      filter == DoorFilter.waitlist || filter == DoorFilter.asked;
  final Object? error;
  final StackTrace? stackTrace;

  /// The guests under [filter], whatever the search and label.
  Iterable<HostDoorGuest> get listed =>
      guests.where((guest) => guest.listedUnder == filter.guestStatus);

  /// How many rows under [filter] are done and only keep their place.
  int get done => listed.where((g) => g.status != filter.guestStatus).length;

  /// The guest who came in last.
  HostDoorGuest? get latest {
    HostDoorGuest? latest;
    for (final guest in guests) {
      final at = guest.checkedInAt;
      if (at == null || guest.status != HostDoorGuestStatus.checkedIn) continue;
      if (latest == null || at.isAfter(latest.checkedInAt!)) latest = guest;
    }
    return latest;
  }

  /// The guests under [filter] that match [query], or [label] while nothing
  /// is typed. A search looks past the label: somebody at the door must
  /// never seem missing because of a filter left on.
  List<HostDoorGuest> get shown => [
    for (final guest in listed)
      if (query.trim().isEmpty
          ? hostRosterInsightMatches(label, guest.insight)
          : guest.matches(query))
        guest,
  ];

  /// How many guests are under [filter], whatever the search.
  int countOf(DoorFilter filter) =>
      guests.where((guest) => guest.status == filter.guestStatus).length;

  int get checkedIn => countOf(DoorFilter.checkedIn);

  /// The row of the guest the last scanned ticket checked in, for the
  /// scanner's success sheet.
  HostDoorGuest? get scanned => scannedAttendeeId == null
      ? null
      : guests.where((g) => g.attendeeId == scannedAttendeeId).firstOrNull;

  /// Everyone booked for tonight: in or still to come.
  int get expected => checkedIn + countOf(DoorFilter.arriving);
}
