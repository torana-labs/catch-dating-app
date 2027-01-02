import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_membership_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_membership_sheet.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceLiveGroupsSection extends ConsumerWidget {
  const EventAssistanceLiveGroupsSection({
    super.key,
    required this.event,
    required this.attendees,
  });
  final Event event;
  final AsyncValue<List<EventAttendee>> attendees;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      EventAssistanceGroupRosterSection(
        guests: [
          // The section shows the list's own loading and failure below.
          for (final a
              in catchAsyncStateFromAsyncValue(attendees).value ??
                  const <EventAttendee>[])
            (id: a.id, name: a.displayName, state: null),
        ],
        loading: attendees.isLoading,
        error: attendees.error,
        onReload: () => ref.invalidate(watchEventAttendeesProvider(event.id)),
        onReview: (id) {
          final scope = EventAssistanceGuestScope(
            organizerId: event.organizerId,
            eventId: event.id,
            attendeeId: id,
          );
          final query = eventAssistanceMembershipProvider(scope);
          if (ref.read(query.exists)) ref.read(query.notifier).reload();
          showCatchBottomSheet<void>(
            context: context,
            builder: (_) => EventAssistanceMembershipSheet(
              scope: scope,
              guestName: attendees.requireValue
                  .firstWhere((a) => a.id == id)
                  .displayName,
            ),
          );
        },
      );
}
