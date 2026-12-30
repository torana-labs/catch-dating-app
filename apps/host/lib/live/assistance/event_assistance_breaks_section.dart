import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/assistance/event_assistance_break_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_provider.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who has stepped out of a night that moves between stops or in groups,
/// and the way to mark someone else. Only checked-in guests can step out.
class EventAssistanceBreaksSection extends ConsumerWidget {
  const EventAssistanceBreaksSection({
    super.key,
    required this.event,
    required this.attendees,
  });

  final Event event;
  final AsyncValue<List<EventAttendee>> attendees;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final list = catchAsyncStateFromAsyncValue(attendees);
    final names = {
      for (final guest in list.value ?? const <EventAttendee>[])
        if (guest.status == EventAttendeeStatus.checkedIn)
          guest.id: guest.displayName,
    };
    final query = eventGuestsAwayProvider(
      organizerId: event.organizerId,
      eventId: event.id,
    );
    final away = names.isEmpty
        ? null
        : catchAsyncStateFromAsyncValue(ref.watch(query));

    void open(String id) => showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventAssistanceBreakSheet(
        scope: EventAssistanceGuestScope(
          organizerId: event.organizerId,
          eventId: event.id,
          attendeeId: id,
        ),
        guestName: names[id]!,
      ),
    );

    final states =
        away?.value ?? const <String, EventAssistanceParticipation>{};
    final roster = EventAssistanceGroupRosterSection(
      key: const ValueKey<String>('event-breaks'),
      title: l10n.eventBreaksTitle,
      body: l10n.eventBreaksBody,
      emptyTitle: l10n.emptyGroupsSweepTitle,
      reviewLabel: l10n.eventBreaksChange,
      guests: [
        for (final MapEntry(:key, :value) in names.entries)
          (id: key, name: value),
      ],
      loading: list.isLoading,
      error: list.error,
      onReload: () => ref.invalidate(watchEventAttendeesProvider(event.id)),
      onReview: open,
      children: [
        if (states.keys.any(names.containsKey))
          CatchFieldLanes.divided(
            children: [
              for (final MapEntry(:key, :value) in states.entries)
                if (names[key] case final name?)
                  CatchField.nav(
                    copy: catchFieldCopy(l10n),
                    key: ValueKey<String>('event-breaks-$key'),
                    title: name,
                    body: _label(l10n, value),
                    onTap: () => open(key),
                  ),
            ],
          ),
      ],
    );
    // Marking someone works without knowing who is already away.
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        roster,
        if (away != null && away.hasError)
          CatchSection.failed(
            message: l10n.loadFailedWhoSteppedOut,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: () => ref.invalidate(query),
          )
        else if (away != null && away.value == null)
          const CatchSection.loading(rows: 1),
      ],
    );
  }

  String _label(AppLocalizations l10n, EventAssistanceParticipation state) {
    switch (state) {
      case EventParticipationDeparted():
        return l10n.eventBreakGone;
      case EventParticipationActive():
        return l10n.eventBreakHere;
      case EventParticipationOnBreak(:final resumeAtUnit):
        // The server names a stop `itinerary:{stop id}`.
        final stop = event.itinerary
            .where((stop) => 'itinerary:${stop.id}' == resumeAtUnit)
            .firstOrNull;
        return stop == null
            ? l10n.eventBreakOnBreak
            : l10n.eventBreakBackAt(stop: stop.title);
    }
  }
}
