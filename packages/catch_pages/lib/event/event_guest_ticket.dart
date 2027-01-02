import 'package:catch_bookings/data/event_ticket_code_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The guest's ticket for an event, the same after booking and on the day:
/// the event, when and where, the guest's name, and the code the door scans.
///
/// The code fills in when the server signs it. No place or codes off is an
/// answer and shows the ticket without one; a failed fetch says so under the
/// ticket and offers Try again.
class EventGuestTicket extends ConsumerWidget {
  const EventGuestTicket({
    super.key,
    required this.event,
    this.organizerName,
    this.paid,
    this.codeSize = CatchQrImageSize.md,
  });

  final Event event;

  /// The organizer, where the page looked the name up; otherwise the name the
  /// event carries.
  final String? organizerName;

  /// What the guest paid, where a payment led here.
  final String? paid;
  final CatchQrImageSize codeSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final code = catchAsyncStateFromAsyncValue(
      ref.watch(eventTicketCodeProvider(event.id)),
    );
    final guest = catchAsyncStateFromAsyncValue(
      ref.watch(watchUserProfileProvider),
    ).value?.accountDisplayName;
    return CatchStack(
      children: [
        CatchTicket(
          title: event.title,
          format: catchFormatForActivity(event.activityKind),
          organiser: organizerName ?? event.organizerSummary?.name,
          formatLabel: event.eventFormat.label,
          facts: [
            CatchTicketFact(
              label: l10n.eventsEventJoinedCelebrationScreenLabelWhen,
              value: AppTimeFormatters.weekdayDayMonthTime(
                event.localStartTime,
              ),
            ),
            CatchTicketFact(
              label: l10n.eventsEventJoinedCelebrationScreenLabelWhere,
              value: event.locationName,
            ),
            if (paid case final paid?)
              CatchTicketFact(
                label: l10n.eventsEventJoinedCelebrationScreenLabelPaid,
                value: paid,
              ),
          ],
          code: code.value?.encode(),
          guest: guest == null || guest.isEmpty ? null : guest,
          codeHint: l10n.eventTicketCodeHint,
          codeLabel: l10n.eventTicketCodeLabel,
          codeSize: codeSize,
        ),
        if (code.error case final error? when code.hasError)
          CatchLocalizedErrorBanner(
            error,
            title: l10n.companionTicketCodeFailed,
            context: AppErrorContext.event,
            onRetry: () => ref.invalidate(eventTicketCodeProvider(event.id)),
          ),
      ],
    );
  }
}
