import 'package:catch_bookings/actions/event_booking_controller.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_pages/event/cross_paths_event_consent_controller.dart';
import 'package:catch_pages/event/cross_paths_event_consent_section.dart';
import 'package:catch_pages/event/event_detail_dock.dart';
import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_pages/event/messages/event_message_preferences_navigation_section.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens [EventManageBookingSheet].
Future<void> showEventManageBookingSheet(
  BuildContext context, {
  required String title,
  required EventDetailDock booking,
}) => showCatchBottomSheet<void>(
  context: context,
  builder: (_) => EventManageBookingSheet(title: title, booking: booking),
);

/// What a guest with a place or a request can change: the event's messages,
/// how their answers are used, whether others going may see them, and giving
/// the place back. The refund rule sits over the button that needs it, and
/// the sheet closes once the place is given back.
class EventManageBookingSheet extends ConsumerStatefulWidget {
  const EventManageBookingSheet({
    super.key,
    required this.title,
    required this.booking,
  });

  final String title;
  final EventDetailDock booking;

  @override
  ConsumerState<EventManageBookingSheet> createState() =>
      _EventManageBookingSheetState();
}

class _EventManageBookingSheetState
    extends ConsumerState<EventManageBookingSheet>
    with EventBookingDockResolver<EventManageBookingSheet> {
  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final event = booking.event;
    for (final mutation in [
      EventBookingController.cancelMutation,
      EventBookingController.leaveWaitlistMutation,
    ]) {
      ref.listen(mutation, (previous, next) {
        if (previous?.isPending == true && next.isSuccess) {
          Navigator.of(context).pop();
        }
      });
    }
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [CrossPathsEventConsentController.setConsentMutation],
      errorContext: AppErrorContext.event,
    );
    final consent = resolveCrossPathsConsent(booking);
    final content = resolveBookingDock(booking);
    final refund = event.effectiveEventPolicy.cancellationPolicy;
    final leaving = content != null && content.leaves ? content : null;
    final rule =
        leaving?.action == EventDetailBookingDockAction.cancelBooking &&
            refund.isApplicable
        ? CatchText(refund.attendeeSummary)
        : null;
    return CatchSheet.sections(
      [
        if (booking.participation != null)
          EventMessagePreferencesNavigationSection(eventId: event.id),
        if (consent.visible)
          CrossPathsEventConsentSection(
            state: consent,
            onChanged: (enabled) =>
                CrossPathsEventConsentController.setConsentMutation.run(
                  ref,
                  (tx) => tx
                      .get(crossPathsEventConsentControllerProvider.notifier)
                      .setConsent(eventId: event.id, enabled: enabled),
                ),
          ),
        // What giving the place back means, right over the button that does it.
        if (leaving?.header != null || rule != null)
          CatchStack(children: [?leaving?.header, ?rule]),
      ],
      title: widget.title,
      secondary: leaving == null
          ? null
          : CatchDockAction(
              key: leaving.primary.key,
              label: leaving.primary.label,
              onPressed: leaving.primary.onPressed,
              loading: leaving.primary.loading,
              destructive: true,
            ),
    );
  }
}
