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
    for (final leaving in [
      EventBookingController.cancelMutation,
      EventBookingController.leaveWaitlistMutation,
    ]) {
      ref.listen(leaving, (previous, next) {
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
    return CatchSheet.standard(
      title: widget.title,
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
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
          if (content != null && content.leaves)
            CatchStack(
              children: [
                ?content.header,
                if (content.action ==
                        EventDetailBookingDockAction.cancelBooking &&
                    refund.isApplicable)
                  CatchText(refund.attendeeSummary),
                CatchButton(
                  key: content.primary.key,
                  label: content.primary.label,
                  variant: CatchButtonVariant.danger,
                  fullWidth: true,
                  status: content.primary.loading
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: content.primary.onPressed,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
