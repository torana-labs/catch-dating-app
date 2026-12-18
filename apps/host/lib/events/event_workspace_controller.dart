import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_dating_app/contexts/audience/data/crm/host_contacts_repository.dart';
import 'package:catch_dating_app/contexts/audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_dating_app/contexts/bookings/data/event_attendee_repository.dart';
import 'package:catch_dating_app/contexts/events/data/event_repository.dart';
import 'package:catch_dating_app/contexts/events/data/read_models/host_event_setup_view_reads.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/insights/data/host_analytics_repository.dart';
import 'package:catch_dating_app/contexts/live/data/event_success_repository.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_runtime.dart';
import 'package:catch_dating_app/contexts/organizers/data/host_event_staff_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer_tags.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_workspace_controller.g.dart';

/// One event of one organizer, the key of every event screen.
@immutable
class HostEventRequest {
  const HostEventRequest({required this.organizerId, required this.eventId});

  final String organizerId;
  final String eventId;

  @override
  bool operator ==(Object other) =>
      other is HostEventRequest &&
      other.organizerId == organizerId &&
      other.eventId == eventId;

  @override
  int get hashCode => Object.hash(organizerId, eventId);
}

/// The team members with access to the event's door, read from the event's
/// staff grants once per visit; granting access happens elsewhere.
@riverpod
Future<HostEventStaffList> hostEventWorkspaceStaff(
  Ref ref,
  HostEventRequest request,
) {
  ref.providesTags({OrganizerTags.eventStaff(request.eventId)});
  return ref
      .watch(hostEventStaffRepositoryProvider)
      .listStaff(organizerId: request.organizerId, eventId: request.eventId);
}

/// The event workspace: the event, its roster insight view and attendees,
/// tonight's plan through their listeners; the door team from the staff
/// read; ticket sales and the arrival message from the setup view's facts,
/// with the cached host report standing in for sales before they exist.
@riverpod
HostEventWorkspaceState hostEventWorkspaceController(
  Ref ref,
  HostEventRequest request,
) {
  final eventRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventProvider(request.eventId)),
  );
  final event = eventRead.value;
  if (event == null) {
    if (eventRead.hasError) {
      return HostEventWorkspaceState(
        status: HostEventWorkspaceStatus.error,
        error: eventRead.error,
      );
    }
    return eventRead.hasData
        ? const HostEventWorkspaceState(
            status: HostEventWorkspaceStatus.missing,
          )
        : const HostEventWorkspaceState.loading();
  }
  if (event.organizerId != request.organizerId) {
    return const HostEventWorkspaceState(
      status: HostEventWorkspaceStatus.missing,
    );
  }
  final roster = catchAsyncStateFromAsyncValue(
    ref.watch(hostEventRosterInsightsProvider(event.id)),
  ).value;
  final attendees = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(event.id)),
  ).value;
  final plan = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  );
  final facts = catchAsyncStateFromAsyncValue(
    ref.watch(
      privateEventSetupViewProvider(
        organizerId: request.organizerId,
        eventId: request.eventId,
      ),
    ),
  ).value?.facts;
  final staff = catchAsyncStateFromAsyncValue(
    ref.watch(hostEventWorkspaceStaffProvider(request)),
  );
  return HostEventWorkspaceState(
    status: HostEventWorkspaceStatus.ready,
    event: event,
    newFaces:
        roster == null ||
            roster.sourceCoverage == HostRosterInsightCoverage.missing
        ? null
        : roster.rows
              .where(
                (row) =>
                    row.signals.contains(HostRosterInsightSignal.firstTime),
              )
              .length,
    people: [
      for (final attendee in (attendees ?? const []).take(3))
        attendee.displayName,
    ],
    plan: plan.whenData(
      (plan) => plan == null
          ? 0
          : EventSuccessRuntime(
              plan: plan,
              event: event,
              now: event.startTime,
            ).runOfShowSteps.length,
    ),
    door: staff.whenData(
      (staff) => [
        for (final member in staff.members)
          if (member.status == HostEventStaffStatus.active) member.displayName,
      ],
    ),
    ticketSalesMinor: facts?.grossMinor ?? _ticketSales(ref, event),
    ticketsSold: facts?.ticketsSold,
    arrivalReady: facts?.arrivalReady,
  );
}

/// The event's ticket sales from the host report, read through its cache;
/// null while it is first read or when the report does not count them.
num? _ticketSales(Ref ref, Event event) {
  final session = catchAsyncStateFromAsyncValue(
    ref.watch(authenticatedSessionProvider),
  ).value;
  if (session == null) return null;
  final report = catchAsyncStateFromAsyncValue(
    ref.watch(hostAnalyticsProvider(_salesRead(session, event))),
  ).value;
  final card = report?.data.summaryCards
      .where((card) => card.id == HostAnalyticsMetricIds.revenue)
      .firstOrNull;
  if (card == null || card.status == HostAnalyticsMetricStatus.missing) {
    return null;
  }
  return card.value;
}

HostAnalyticsRead _salesRead(AuthenticatedSession session, Event event) =>
    HostAnalyticsRead(
      session,
      HostAnalyticsQuery(
        organizerId: event.organizerId,
        eventId: event.id,
        rangePreset: HostAnalyticsRangePreset.twelveMonths,
      ),
    );

/// The commands that start this screen's reads again.
@riverpod
HostEventWorkspaceReadActions hostEventWorkspaceReadActions(Ref ref) =>
    HostEventWorkspaceReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostEventWorkspaceReadActions {
  HostEventWorkspaceReadActions(this._ref);

  final Ref _ref;

  /// Starts every read the workspace composes again after one failed. A
  /// read that was healthy keeps showing its value while it reloads.
  void retryHostEventWorkspaceReads(HostEventRequest request) {
    final eventId = request.eventId;
    _ref
      ..invalidate(watchEventProvider(eventId))
      ..invalidate(hostEventRosterInsightsProvider(eventId))
      ..invalidate(watchEventAttendeesProvider(eventId))
      ..invalidate(watchEventSuccessPlanProvider(eventId))
      ..invalidate(
        privateEventSetupViewProvider(
          organizerId: request.organizerId,
          eventId: eventId,
        ),
      )
      ..invalidate(hostEventWorkspaceStaffProvider(request));
    final event = _ref.read(watchEventProvider(eventId)).value;
    final session = _ref.read(authenticatedSessionProvider).value;
    if (event != null && session != null) {
      _ref.invalidate(hostAnalyticsProvider(_salesRead(session, event)));
    }
  }
}
