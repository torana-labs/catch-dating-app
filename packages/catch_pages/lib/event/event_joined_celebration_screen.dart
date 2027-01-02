import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_guest_ticket.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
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
class EventJoinedCelebrationScreen extends StatelessWidget {
  const EventJoinedCelebrationScreen({
    super.key,
    required this.event,
    required this.onViewEvent,
    required this.onBackHome,
    this.organizerName,
    this.paymentData,
    this.onAddToCalendar,
    this.onOpenDirections,
    this.onInviteFriend,
    this.viewEventKey,
    this.backHomeKey,
  });

  final Event event;
  final String? organizerName;
  final PaymentConfirmationData? paymentData;
  final VoidCallback onViewEvent;
  final VoidCallback onBackHome;
  final VoidCallback? onAddToCalendar;
  final VoidCallback? onOpenDirections;
  final VoidCallback? onInviteFriend;
  final Key? viewEventKey;
  final Key? backHomeKey;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
        body: CatchPageBody.sections([
          CatchStack(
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
          EventGuestTicket(
            event: event,
            organizerName: organizerName,
            paid: paid,
          ),
          if (onAddToCalendar != null || onOpenDirections != null)
            CatchActionRow.equal([
              if (onAddToCalendar != null)
                CatchDockAction(
                  key: EventTicketScreenKeys.addToCalendar,
                  label:
                      l10n.paymentsPaymentConfirmationScreenLabelAddToCalendar,
                  icon: CatchIcons.addToCalendar,
                  onPressed: onAddToCalendar,
                ),
              if (onOpenDirections != null)
                CatchDockAction(
                  key: EventTicketScreenKeys.directions,
                  label:
                      l10n.paymentsPaymentConfirmationScreenLabelGetDirections,
                  icon: CatchIcons.directions,
                  onPressed: onOpenDirections,
                ),
            ]),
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
              actions: [
                CatchNoticeAction(
                  key: EventTicketScreenKeys.inviteFriend,
                  label:
                      l10n.paymentsPaymentConfirmationScreenLabelInviteFriend,
                  onPressed: onInviteFriend,
                ),
              ],
            ),
          if (paymentData != null)
            CatchSection(
              children: [
                CatchFactRow(
                  label: l10n.eventsEventJoinedCelebrationScreenLabelPaymentId,
                  value: paymentData.paymentId,
                ),
              ],
            ),
        ], lane: CatchPageBodySize.reading),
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
