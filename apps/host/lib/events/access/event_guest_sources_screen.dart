import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/access/check_in_qr_section.dart';
import 'package:catch_host_app/events/access/door_poster_sheet.dart';
import 'package:catch_host_app/events/access/outmore_booking_block.dart';
import 'package:catch_host_app/events/access/outmore_booking_section.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart';
import 'package:catch_host_app/events/widgets/host_awaited_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Where an event's guests come from, for events booked here or elsewhere:
/// booking in the apps ([OutmoreBookingSection], `configureEventRegistration`),
/// the guests the host adds ([HostOperationalRosterBody], with the Luma event it
/// may keep up with), and the check-in link and QR for an event run elsewhere
/// ([HostEventCheckInQrSheet], `createEventVenueSession`).
class HostEventGuestSourcesScreen extends ConsumerWidget {
  const HostEventGuestSourcesScreen({super.key, required this.request});

  final HostEventRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // Kept while the page is open: it knows the revision its last change left,
    // for the next one made before the event is read again.
    ref.watch(hostEventBookingControllerProvider);

    // Opens or closes booking; the section shows the error.
    void setRegistration(Event event, bool on) {
      HostEventBookingController.publicRegistrationMutation
          .run(
            ref,
            (tx) => tx
                .get(hostEventBookingControllerProvider.notifier)
                .setPublicRegistration(event: event, enabled: on),
          )
          .ignore();
    }

    void fix(Event event, OutmoreBookingFix fix) {
      final path = {'organizerId': event.organizerId, 'eventId': event.id};
      switch (fix) {
        case OutmoreBookingFix.page:
          context.pushNamed(
            Routes.hostOrganizerScreen.name,
            queryParameters: {'organizerId': event.organizerId, 'tab': 'page'},
          );
        // An event from before the setup view has no such page.
        case OutmoreBookingFix.whoCanBook when event.setupRevision != null:
          context.pushNamed(
            Routes.hostEventPublicationScreen.name,
            pathParameters: path,
          );
        case OutmoreBookingFix.whoCanBook || OutmoreBookingFix.editEvent:
          context.pushNamed(
            Routes.hostAppEditEventScreen.name,
            pathParameters: path,
            extra: event,
          );
      }
    }

    // The poster takes the sheet's place: over it, neither could be read.
    Future<void> showCheckInQr(Event event) async {
      final posterLink = await showCatchBottomSheet<Uri>(
        context: context,
        builder: (_) => HostEventCheckInQrSheet(event: event),
      );
      if (posterLink == null || !context.mounted) return;
      await showHostDoorPoster(
        context,
        eventName: event.name,
        joinLink: posterLink,
        share: ref.read(externalShareControllerProvider),
      );
    }

    final eventRead = ref.watch(watchEventProvider(request.eventId));
    final organizerRead = ref.watch(
      watchOrganizerProvider(request.organizerId),
    );
    final event = catchAsyncStateFromAsyncValue(eventRead).value;
    final organizer = catchAsyncStateFromAsyncValue(organizerRead).value;
    final registration = ref.watch(
      HostEventBookingController.publicRegistrationMutation,
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-guest-sources-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          kicker: event?.title,
          title: l10n.hostEventsGuestSourcesTitle,
        ),
        body: event == null || organizer == null
            ? HostAwaitedBody(
                error: eventRead.error ?? organizerRead.error,
                missing:
                    catchAsyncStateFromAsyncValue(eventRead).hasData &&
                    catchAsyncStateFromAsyncValue(organizerRead).hasData,
                onRetry: () => ref
                  ..invalidate(watchEventProvider(request.eventId))
                  ..invalidate(watchOrganizerProvider(request.organizerId)),
                failed: l10n.hostEventsWorkspaceErrorTitle,
                gone: l10n.hostEventsMissingTitle,
              )
            : HostOperationalRosterBody(
                leading: [
                  OutmoreBookingSection(
                    organizer: organizer,
                    event: event,
                    now: ref.watch(appClockProvider).now(),
                    mutation: registration,
                    onChanged: (on) => setRegistration(event, on),
                    onFix: (page) => fix(event, page),
                  ),
                ],
                trailing: [
                  if (event.isExternalCompanion && event.hasWebRuntime)
                    CatchSection(
                      children: [
                        CatchLinkRow(
                          key: const ValueKey<String>('host-event-check-in-qr'),
                          title:
                              l10n.hostsHostEventAttendancePanelTitleCheckInQr,
                          support:
                              l10n.hostsHostEventAttendancePanelBodyCheckInQr,
                          onTap: () => unawaited(showCheckInQr(event)),
                        ),
                      ],
                    ),
                ],
                eventId: event.id,
                organizerId: event.organizerId,
                bookingProvider: event.eventOrigin?.provider,
                suggestedRevenueAmountMinor: event.priceInPaise,
                revenueCurrency: event.currency,
              ),
      ),
    );
  }
}
