import 'package:catch_dating_app/contexts/bookings/data/event_ticket_code_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Keys the ticket screen exposes to tests.
abstract final class EventTicketScreenKeys {
  static const addToCalendar = ValueKey<String>('event_ticket.add_to_calendar');
  static const directions = ValueKey<String>('event_ticket.directions');
  static const inviteFriend = ValueKey<String>('event_ticket.invite_friend');
  static const referral = ValueKey<String>('event_ticket.referral');
  static const headsUp = ValueKey<String>('event_ticket.heads_up');
}

/// The ticket screen after a booking: "You're in", the guest's ticket with
/// the code the door scans, then the next things to do. A paid booking
/// also shows what was paid and the payment's reference.
class EventJoinedCelebrationScreen extends ConsumerWidget {
  const EventJoinedCelebrationScreen({
    super.key,
    required this.event,
    required this.onViewEvent,
    required this.onBackHome,
    this.organizerName,
    this.guestName,
    this.paymentData,
    this.onAddToCalendar,
    this.onOpenDirections,
    this.onInviteFriend,
    this.viewEventKey,
    this.backHomeKey,
  });

  final Event event;
  final String? organizerName;
  final String? guestName;
  final PaymentConfirmationData? paymentData;
  final VoidCallback onViewEvent;
  final VoidCallback onBackHome;
  final VoidCallback? onAddToCalendar;
  final VoidCallback? onOpenDirections;
  final VoidCallback? onInviteFriend;
  final Key? viewEventKey;
  final Key? backHomeKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // The code fills in when the server signs it. No place or codes off is
    // an answer and shows the ticket without one; a failed fetch says so
    // under the ticket and offers Try again.
    final code = catchAsyncStateFromAsyncValue(
      ref.watch(eventTicketCodeProvider(event.id)),
    );
    final ticket = code.value;
    final paymentData = this.paymentData;
    final paid = paymentData == null
        ? null
        : EventFormatters.priceInPaise(
            paymentData.amountInPaise,
            currencyCode: paymentData.currency,
          );
    final onAddToCalendar = this.onAddToCalendar;
    final onOpenDirections = this.onOpenDirections;
    final onInviteFriend = this.onInviteFriend;
    final format = catchFormatForActivity(event.activityKind);
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.moment,
          back: CatchTopBarBack(
            label: l10n.eventsEventJoinedCelebrationScreenLabelBackToHome,
            onPressed: onBackHome,
            close: true,
          ),
        ),
        body: CatchPageBody(
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              CatchStack(
                gap: CatchStackGap.g4,
                children: [
                  CatchText(
                    l10n.eventsEventJoinedCelebrationScreenEyebrowBookingConfirmed,
                    variant: CatchTextVariant.labelKicker,
                    tone: CatchTextTone.secondary,
                  ),
                  CatchText(
                    l10n.eventsEventJoinedCelebrationScreenTitleYouReIn,
                    variant: CatchTextVariant.pageTitle,
                  ),
                  if (paid != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: CatchBadge(
                        label: l10n.eventTicketPaid(amount: paid),
                        tone: CatchBadgeTone.success,
                      ),
                    ),
                ],
              ),
              CatchGuestTicket(
                title: event.title,
                format: format,
                organiser: organizerName,
                formatLabel: event.eventFormat.label,
                facts: [
                  CatchGuestTicketFact(
                    label: l10n.eventsEventJoinedCelebrationScreenLabelWhen,
                    value:
                        '${event.shortDateLabel}, '
                        '${EventFormatters.time(event.localStartTime)}',
                  ),
                  CatchGuestTicketFact(
                    label: l10n.eventsEventJoinedCelebrationScreenLabelWhere,
                    value: event.locationName,
                  ),
                  if (paid != null)
                    CatchGuestTicketFact(
                      label: l10n.eventsEventJoinedCelebrationScreenLabelPaid,
                      value: paid,
                    ),
                ],
                code: ticket?.ticketCode,
                codeValue: ticket?.encode(),
                guest: guestName,
                codeHint: l10n.eventTicketCodeHint,
                codeLabel: l10n.eventTicketCodeLabel,
              ),
              if (code.error case final error? when code.hasError)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                  onRetry: () =>
                      ref.invalidate(eventTicketCodeProvider(event.id)),
                ),
              if (onAddToCalendar != null || onOpenDirections != null)
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  equal: true,
                  children: [
                    if (onAddToCalendar != null)
                      CatchButton(
                        key: EventTicketScreenKeys.addToCalendar,
                        label: l10n
                            .paymentsPaymentConfirmationScreenLabelAddToCalendar,
                        variant: CatchButtonVariant.secondary,
                        leading: CatchIcon(CatchIcons.addToCalendar),
                        fullWidth: true,
                        onPressed: onAddToCalendar,
                      ),
                    if (onOpenDirections != null)
                      CatchButton(
                        key: EventTicketScreenKeys.directions,
                        label: l10n
                            .paymentsPaymentConfirmationScreenLabelGetDirections,
                        variant: CatchButtonVariant.secondary,
                        leading: CatchIcon(CatchIcons.directions),
                        fullWidth: true,
                        onPressed: onOpenDirections,
                      ),
                  ],
                ),
              CatchNotice.inline(
                key: EventTicketScreenKeys.headsUp,
                tone: CatchNoticeTone.neutral,
                title: l10n.paymentsPaymentConfirmationScreenTextHeadsUp,
                // The water-bottle note is a run's; other formats keep the
                // arrival and staying-in-touch part.
                body: format == CatchFormat.run
                    ? l10n.paymentsPaymentConfirmationScreenTextBringAWaterBottle
                    : l10n.eventsEventJoinedCelebrationScreenNoteArriveByTheMeeting,
              ),
              if (onInviteFriend != null)
                CatchNotice.inline(
                  key: EventTicketScreenKeys.referral,
                  tone: CatchNoticeTone.event,
                  icon: CatchIcons.addPerson,
                  title: l10n
                      .paymentsPaymentConfirmationScreenTextBringSomeoneYouActually,
                  body: l10n
                      .paymentsPaymentConfirmationScreenTextTheBestInvitesHappen,
                  footer: CatchButton(
                    key: EventTicketScreenKeys.inviteFriend,
                    label:
                        l10n.paymentsPaymentConfirmationScreenLabelInviteFriend,
                    variant: CatchButtonVariant.secondary,
                    leading: CatchIcon(
                      CatchIcons.platformShare(platform: defaultTargetPlatform),
                    ),
                    onPressed: onInviteFriend,
                  ),
                ),
              if (paymentData != null)
                CatchSection.fieldRows(
                  children: [
                    CatchField.read(
                      copy: catchFieldCopy(l10n),
                      title:
                          l10n.eventsEventJoinedCelebrationScreenLabelPaymentId,
                      valueText: paymentData.paymentId,
                    ),
                  ],
                ),
            ],
          ),
        ),
        dock: CatchDock(
          primary: CatchDockAction(
            key: viewEventKey,
            label: l10n.eventsEventJoinedCelebrationScreenLabelViewEvent,
            onPressed: onViewEvent,
          ),
          secondary: CatchDockAction(
            key: backHomeKey,
            label: l10n.eventsEventJoinedCelebrationScreenLabelBackToHome,
            onPressed: onBackHome,
          ),
        ),
      ),
    );
  }
}
