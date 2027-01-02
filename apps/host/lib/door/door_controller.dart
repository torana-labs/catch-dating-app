import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/event_staff_presence_repository.dart';
import 'package:catch_bookings/data/event_ticket_code_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/event_runtime_claim_repository.dart';
import 'package:catch_host_app/door/door_scan_state.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart'
    show HostManualGuest;
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'door_controller.g.dart';

/// A roster command the door sent for a Catch guest and is waiting to see
/// in the participation listener.
enum DoorAwaiting { letIn, offer }

/// The door's own state for one event: the filters, the search, the local
/// attendance outbox, check-ins in flight and roster commands not yet seen
/// by the listeners. None of it is server data.
@immutable
class DoorSessionState {
  const DoorSessionState({
    this.filter = DoorFilter.arriving,
    this.query = '',
    this.label = HostRosterInsightFilter.all,
    this.outbox = const HostAttendanceOutboxSummary([]),
    this.flips = const <String, bool>{},
    this.awaiting = const <String, DoorAwaiting>{},
    this.scannedAttendeeId,
    this.kept = const <String, HostDoorGuest>{},
  });

  final DoorFilter filter;
  final String query;
  final HostRosterInsightFilter label;
  final HostAttendanceOutboxSummary outbox;

  /// Check-ins in flight, by attendee id: where each row is going until the
  /// attendee listener confirms it.
  final Map<String, bool> flips;

  /// Roster commands sent, by user id, until the participation listener
  /// shows their result.
  final Map<String, DoorAwaiting> awaiting;

  /// The guest the last scanned ticket checked in, while the scanner's
  /// success sheet shows them.
  final String? scannedAttendeeId;

  /// The guests checked in or let in from the list on screen, by attendee id,
  /// as they were then: each keeps that place until the host leaves the list.
  final Map<String, HostDoorGuest> kept;

  DoorSessionState copyWith({
    DoorFilter? filter,
    String? query,
    HostRosterInsightFilter? label,
    HostAttendanceOutboxSummary? outbox,
    Map<String, bool>? flips,
    Map<String, DoorAwaiting>? awaiting,
    String? scannedAttendeeId,
    bool clearScanned = false,
    Map<String, HostDoorGuest>? kept,
  }) => DoorSessionState(
    filter: filter ?? this.filter,
    query: query ?? this.query,
    label: label ?? this.label,
    outbox: outbox ?? this.outbox,
    flips: flips ?? this.flips,
    awaiting: awaiting ?? this.awaiting,
    scannedAttendeeId: clearScanned
        ? null
        : scannedAttendeeId ?? this.scannedAttendeeId,
    kept: kept ?? this.kept,
  );
}

/// The door's commands and local state. Check-in and undo go through the
/// attendance outbox; let in and offer through the roster commands. After
/// a command nothing is invalidated: the listeners deliver the result, and
/// the local state lets go once they have.
@riverpod
class DoorSession extends _$DoorSession {
  /// Approving or rejecting a web guest's claim to a name on the list.
  static final reviewClaimMutation = Mutation<void>();

  @override
  DoorSessionState build(String eventId) {
    ref.listen(watchEventAttendeesProvider(eventId), (_, next) {
      final attendees = next.value;
      if (attendees != null) _confirmFlips(attendees);
    });
    return const DoorSessionState();
  }

  var _confirmingRoster = false;

  /// Starts confirming roster commands from the participation listener on
  /// the first one, so staff, who never send one and may not read the
  /// participations, never open it.
  void _confirmRosterCommands() {
    if (_confirmingRoster) return;
    _confirmingRoster = true;
    ref.listen(watchEventParticipationsForEventProvider(eventId), (_, next) {
      final participations = next.value;
      if (participations != null) _confirmAwaiting(participations);
    });
  }

  void setFilter(DoorFilter filter) =>
      state = state.copyWith(filter: filter, kept: const {});

  /// Checks in, lets in or offers from [guest]'s row, which keeps its place
  /// in the list on screen.
  Future<void> act(HostDoorGuest guest) async {
    final uid = guest.userId;
    state = state.copyWith(kept: {...state.kept, guest.attendeeId: guest});
    try {
      await switch (guest.status) {
        HostDoorGuestStatus.arriving => toggleAttendance(guest.attendeeId),
        HostDoorGuestStatus.asked when uid != null => letIn(uid),
        HostDoorGuestStatus.waitlist when uid != null => offer(uid),
        _ => Future<void>.value(),
      };
    } catch (_) {
      if (ref.mounted) letGo(guest.attendeeId);
      rethrow;
    }
  }

  /// Takes the rows that are done out of the list, or only [attendeeId]'s.
  void letGo([String? attendeeId]) => state = state.copyWith(
    kept: attendeeId == null ? const {} : ({...state.kept}..remove(attendeeId)),
  );

  /// Approves (as [attendeeId]) or rejects a web guest's claim, through the
  /// existing runtime claim review; the claims and attendees listeners
  /// deliver the result.
  Future<void> reviewClaim({
    required String uid,
    required EventRuntimeClaimDecision decision,
    String? attendeeId,
  }) => ref
      .read(hostOperationalRosterControllerProvider)
      .reviewRuntimeClaim(
        eventId: eventId,
        uid: uid,
        decision: decision,
        attendeeId: attendeeId,
      );

  /// Narrows the list to one label, or back to everyone.
  void setLabel(HostRosterInsightFilter label) =>
      state = state.copyWith(label: label, kept: const {});

  void setQuery(String query) =>
      state = state.copyWith(query: query, kept: const {});

  /// Reads the attendance changes this phone still holds for the event.
  Future<void> loadOutbox() async {
    final outbox = await ref
        .read(hostOperationalRosterControllerProvider)
        .loadAttendanceOutbox(eventId);
    if (ref.mounted) state = state.copyWith(outbox: outbox);
  }

  /// Sends the attendance changes this phone holds, once it is online.
  Future<void> flushOutbox() async {
    final outbox = await ref
        .read(hostOperationalRosterControllerProvider)
        .flushAttendanceOutbox(eventId);
    if (ref.mounted) state = state.copyWith(outbox: outbox);
  }

  /// Drops the changes the server refused, after the host has seen them.
  Future<void> discardRefused() async {
    final outbox = await ref
        .read(hostOperationalRosterControllerProvider)
        .clearAttendanceConflicts(eventId);
    if (ref.mounted) state = state.copyWith(outbox: outbox);
  }

  /// Undoes [attendeeId]'s check-in. Someone else at the door may have undone
  /// it first; then there is nothing to do.
  Future<void> undo(String attendeeId) async {
    letGo(attendeeId);
    final attendee = ref
        .read(watchEventAttendeesProvider(eventId))
        .value
        ?.where((attendee) => attendee.id == attendeeId)
        .firstOrNull;
    if (attendee?.isCheckedIn ?? false) await toggleAttendance(attendeeId);
  }

  /// Checks a guest in, or undoes it, through the attendance outbox. The row
  /// flips now; the attendee listener confirms it.
  Future<void> toggleAttendance(String attendeeId) async {
    final attendee = ref
        .read(watchEventAttendeesProvider(eventId))
        .value
        ?.where((attendee) => attendee.id == attendeeId)
        .firstOrNull;
    if (attendee == null || state.flips.containsKey(attendeeId)) return;
    state = state.copyWith(
      flips: {...state.flips, attendeeId: !attendee.isCheckedIn},
    );
    try {
      final outbox = await ref
          .read(hostOperationalRosterControllerProvider)
          .setAttendance(
            eventId: eventId,
            attendee: attendee,
            clientOperationId: doorOperationId(attendeeId),
          );
      if (!ref.mounted) return;
      state = state.copyWith(outbox: outbox);
      _confirmFlips(ref.read(watchEventAttendeesProvider(eventId)).value);
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(flips: {...state.flips}..remove(attendeeId));
      }
      rethrow;
    }
  }

  /// Checks in the guest a scanned ticket names: the server says whose
  /// ticket it is, and the attendance outbox checks them in like a tap on
  /// their row. Returns why nobody was checked in, or null when the success
  /// sheet now shows the guest.
  Future<DoorScanNotice?> scanTicket(String ticketCode) async {
    final EventTicketResolution ticket;
    try {
      ticket = await ref
          .read(eventTicketCodeRepositoryProvider)
          .resolveTicketCode(eventId: eventId, ticketCode: ticketCode);
    } catch (error, stackTrace) {
      final notice = doorTicketNoticeFor(error);
      // A refused ticket is an expected answer the door shows as it is; any
      // other failure shows as unavailable and is logged so it stays visible.
      if (notice == DoorScanNotice.unavailable && ref.mounted) {
        app_ops.logAppError(
          error,
          stackTrace: stackTrace,
          context: const app_ops.AppErrorContext(
            operation: app_ops.AppOperation.ui,
            action: 'resolve a scanned ticket at the door',
            resource: 'event_ticket_code',
          ),
          logError: ref.read(errorLoggerProvider),
        );
      }
      return notice;
    }
    if (!ref.mounted) return null;
    if (ticket.eventId != eventId) return DoorScanNotice.otherEvent;
    if (ticket.status == EventAttendeeStatus.invited ||
        ticket.status == EventAttendeeStatus.waitlisted) {
      return DoorScanNotice.notBooked;
    }
    final attendee = ref
        .read(watchEventAttendeesProvider(eventId))
        .value
        ?.where((attendee) => attendee.id == ticket.attendeeId)
        .firstOrNull;
    if (attendee == null) return DoorScanNotice.notBooked;
    state = state.copyWith(scannedAttendeeId: ticket.attendeeId);
    if (!attendee.isCheckedIn && !ticket.isCheckedIn) {
      await toggleAttendance(ticket.attendeeId);
    }
    return null;
  }

  /// Says this phone's manager or staff member is on the door. A refused or
  /// failed heartbeat only leaves them out of the others' door team.
  Future<void> heartbeat() async {
    try {
      await ref.read(eventStaffPresenceRepositoryProvider).heartbeat(eventId);
    } on Object {
      return;
    }
  }

  /// Lets the success sheet go, for the next ticket.
  void clearScanned() => state = state.copyWith(clearScanned: true);

  /// Undoes the check-in the last scanned ticket made.
  Future<void> undoScanned() async {
    final attendeeId = state.scannedAttendeeId;
    if (attendeeId == null) return;
    state = state.copyWith(clearScanned: true);
    await toggleAttendance(attendeeId);
  }

  /// Approves a guest's request to join.
  Future<void> letIn(String userId) => _roster(
    userId,
    DoorAwaiting.letIn,
    () => ref
        .read(hostEventBookingControllerProvider.notifier)
        .approveJoinRequest(eventId: eventId, userId: userId),
  );

  /// Offers a waitlisted guest a place.
  Future<void> offer(String userId) => _roster(
    userId,
    DoorAwaiting.offer,
    () => ref
        .read(hostEventBookingControllerProvider.notifier)
        .createWaitlistOffer(eventId: eventId, userId: userId),
  );

  /// Adds a walk-in to tonight's guest list.
  Future<EventAttendeeImportResult> addWalkIn(HostManualGuest guest) => ref
      .read(hostOperationalRosterControllerProvider)
      .importAttendees(
        eventId: eventId,
        importKey: guest.importKey,
        fileName: 'manual-entry',
        format: EventAttendeeImportFormat.manual,
        rows: [guest.row],
      );

  Future<void> _roster(
    String userId,
    DoorAwaiting kind,
    Future<void> Function() command,
  ) async {
    if (state.awaiting.containsKey(userId)) return;
    _confirmRosterCommands();
    state = state.copyWith(awaiting: {...state.awaiting, userId: kind});
    try {
      await command();
      if (!ref.mounted) return;
      _confirmAwaiting(
        ref.read(watchEventParticipationsForEventProvider(eventId)).value,
      );
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(awaiting: {...state.awaiting}..remove(userId));
      }
      rethrow;
    }
  }

  void _confirmFlips(List<EventAttendee>? attendees) {
    if (attendees == null || state.flips.isEmpty) return;
    final byId = {for (final attendee in attendees) attendee.id: attendee};
    final waiting = state.outbox.entries
        .where((entry) => entry.status == HostAttendanceOutboxStatus.pending)
        .map((entry) => entry.attendeeId)
        .toSet();
    final flips = {
      for (final MapEntry(:key, :value) in state.flips.entries)
        if (byId[key] case final attendee?
            when attendee.isCheckedIn != value || waiting.contains(key))
          key: value,
    };
    if (flips.length != state.flips.length) {
      state = state.copyWith(flips: flips);
    }
  }

  void _confirmAwaiting(List<EventParticipation>? participations) {
    if (participations == null || state.awaiting.isEmpty) return;
    final byUid = {for (final p in participations) p.uid: p};
    final awaiting = {
      for (final MapEntry(:key, :value) in state.awaiting.entries)
        if (byUid[key] case final participation?
            when switch (value) {
              DoorAwaiting.letIn =>
                participation.hostApprovalStatus ==
                    EventJoinRequestStatus.pending,
              DoorAwaiting.offer =>
                participation.status == EventParticipationStatus.waitlisted &&
                    participation.waitlistOfferStatus !=
                        EventWaitlistOfferStatus.active &&
                    participation.waitlistOfferStatus !=
                        EventWaitlistOfferStatus.accepted,
            })
          key: value,
    };
    if (awaiting.length != state.awaiting.length) {
      state = state.copyWith(awaiting: awaiting);
    }
  }
}

/// What the scanner says when the server would not resolve a ticket.
DoorScanNotice doorTicketNoticeFor(Object error) {
  final reason = backendCallableErrorDetails(
    error,
    code: 'failed-precondition',
  )?['reason'];
  return switch (reason) {
    'invalidTicket' => DoorScanNotice.notATicket,
    'ticketCancelled' => DoorScanNotice.cancelled,
    _ => DoorScanNotice.unavailable,
  };
}

/// A fresh idempotency key for one attendance change.
String doorOperationId(String attendeeId) =>
    'door_${attendeeId.hashCode.abs().toRadixString(36)}_'
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

/// The door for one event, composed from its listeners: the attendees
/// (who is booked and who is in), the participations (who is waiting or
/// asking), the roster labels (first-timers and history) and the event,
/// with the door's own outbox, filter and search over them.
///
/// Without [manage] (event staff) it leaves out the participations and the
/// roster labels: staff see the booked guests only, as the rules allow.
@riverpod
DoorState doorController(Ref ref, String eventId, {bool manage = true}) {
  final attendeesValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(eventId)),
  );
  final attendees = attendeesValue.value;
  if (attendees == null) {
    return switch (attendeesValue) {
      CatchAsyncState(:final error?, :final stackTrace) => DoorState(
        status: DoorStatus.error,
        error: error,
        stackTrace: stackTrace,
      ),
      _ => const DoorState.loading(),
    };
  }
  final participations = manage
      ? catchAsyncStateFromAsyncValue(
          ref.watch(watchEventParticipationsForEventProvider(eventId)),
        )
      : const CatchAsyncState.data(<EventParticipation>[]);
  final insights = manage
      ? catchAsyncStateFromAsyncValue(
          ref.watch(hostEventRosterInsightsProvider(eventId)),
        ).value
      : null;
  final session = ref.watch(doorSessionProvider(eventId));
  return DoorState(
    status: DoorStatus.content,
    event: catchAsyncStateFromAsyncValue(
      ref.watch(watchEventProvider(eventId)),
    ).value,
    guests: doorGuests(
      attendees: attendees,
      participations: participations.value ?? const [],
      insights: insights,
      session: session,
    ),
    filter: session.filter,
    query: session.query,
    label: session.label,
    needsReview: session.outbox.needsReviewCount,
    requests: participations.whenData((_) {}),
    scannedAttendeeId: session.scannedAttendeeId,
    team: doorTeam(
      presence: catchAsyncStateFromAsyncValue(
        ref.watch(watchEventStaffPresenceProvider(eventId)),
      ).value,
      selfUid: catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value,
      now: DateTime.now(),
    ),
  );
}

/// The other managers and staff on the door at [now], most recent first: a
/// lapsed heartbeat or this phone's own row is left out.
List<String> doorTeam({
  required List<EventStaffPresence>? presence,
  required String? selfUid,
  required DateTime now,
}) => [
  for (final row in presence ?? const <EventStaffPresence>[])
    if (row.uid != selfUid && row.isCurrentAt(now)) row.displayName,
];

/// The command that starts the door's reads again.
@riverpod
HostDoorReadActions hostDoorReadActions(Ref ref) => HostDoorReadActions(ref);

/// Starts the door's reads again after one failed.
class HostDoorReadActions {
  HostDoorReadActions(this._ref);

  final Ref _ref;

  /// Starts the door's listeners again after the guest list failed.
  void retryDoorReads(String eventId, {bool manage = true}) {
    _ref.invalidate(watchEventAttendeesProvider(eventId));
    if (!manage) return;
    if (_ref.read(watchEventParticipationsForEventProvider(eventId)).hasError) {
      _ref.invalidate(watchEventParticipationsForEventProvider(eventId));
    }
    if (_ref.read(hostEventRosterInsightsProvider(eventId)).hasError) {
      _ref.invalidate(hostEventRosterInsightsProvider(eventId));
    }
  }
}

/// The door's guests in door order: arriving by name, in with the latest
/// first, the waitlist in its order and requests oldest first. A pending
/// outbox change or a check-in in flight shows where the row is going.
List<HostDoorGuest> doorGuests({
  required List<EventAttendee> attendees,
  required List<EventParticipation> participations,
  required HostEventRosterInsights? insights,
  required DoorSessionState session,
}) {
  final byUid = {for (final p in participations) p.uid: p};
  final labels =
      insights?.byAttendeeId ?? const <String, HostEventRosterInsight>{};
  final waitlisted =
      participations
          .where(
            (p) =>
                p.status == EventParticipationStatus.waitlisted &&
                p.hostApprovalStatus != EventJoinRequestStatus.pending,
          )
          .toList()
        ..sort(
          (a, b) => (a.waitlistedAt ?? a.createdAt).compareTo(
            b.waitlistedAt ?? b.createdAt,
          ),
        );
  final positions = {
    for (final (index, p) in waitlisted.indexed) p.uid: index + 1,
  };
  final guests = <HostDoorGuest>[];
  for (final attendee in attendees) {
    if (attendee.status == EventAttendeeStatus.cancelled) continue;
    final uid = attendee.linkedUid;
    final participation = uid == null ? null : byUid[uid];
    final label = labels[attendee.id];
    final entry = session.outbox.forAttendee(attendee.id);
    final pending = entry?.status == HostAttendanceOutboxStatus.pending;
    final flip = session.flips[attendee.id];
    final HostDoorGuestStatus status;
    if (attendee.status == EventAttendeeStatus.waitlisted) {
      status =
          participation?.hostApprovalStatus == EventJoinRequestStatus.pending
          ? HostDoorGuestStatus.asked
          : HostDoorGuestStatus.waitlist;
    } else {
      final checkedIn = pending
          ? entry!.desiredCheckedIn
          : flip ?? attendee.isCheckedIn;
      status = checkedIn
          ? HostDoorGuestStatus.checkedIn
          : HostDoorGuestStatus.arriving;
    }
    final offerStatus = participation?.waitlistOfferStatus;
    guests.add(
      HostDoorGuest(
        attendeeId: attendee.id,
        userId: uid,
        name: attendee.displayName,
        status: status,
        firstTime:
            label?.signals.contains(HostRosterInsightSignal.firstTime) ?? false,
        priorNights: label?.priorAttendedEventCount,
        insight: label,
        paidMinor: attendee.revenueAmountMinor,
        paidCurrency: attendee.revenueCurrency,
        partySize: attendee.partySize,
        checkedInAt: attendee.isCheckedIn ? attendee.checkedInAt : null,
        askedAt: participation?.waitlistedAt ?? participation?.createdAt,
        waitlistPosition: uid == null ? null : positions[uid],
        offered:
            offerStatus == EventWaitlistOfferStatus.active ||
            offerStatus == EventWaitlistOfferStatus.accepted,
        syncing: pending,
        busy:
            (flip != null && !pending) ||
            (uid != null && session.awaiting.containsKey(uid)),
        keptUnder: session.kept[attendee.id]?.status,
      ),
    );
  }
  // A row that keeps its place is sorted by what the guest was then.
  int order(HostDoorGuest first, HostDoorGuest second) {
    final a = session.kept[first.attendeeId] ?? first;
    final b = session.kept[second.attendeeId] ?? second;
    if (a.status != b.status) return a.status.index - b.status.index;
    return switch (a.status) {
      HostDoorGuestStatus.arriving => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
      HostDoorGuestStatus.checkedIn => (b.checkedInAt ?? _farFuture).compareTo(
        a.checkedInAt ?? _farFuture,
      ),
      HostDoorGuestStatus.waitlist => (a.waitlistPosition ?? 1 << 20).compareTo(
        b.waitlistPosition ?? 1 << 20,
      ),
      HostDoorGuestStatus.asked => (a.askedAt ?? _farFuture).compareTo(
        b.askedAt ?? _farFuture,
      ),
    };
  }

  return List<HostDoorGuest>.unmodifiable(guests..sort(order));
}

final _farFuture = DateTime(9999);
