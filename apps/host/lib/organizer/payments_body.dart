import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/connection_copy.dart';
import 'package:catch_host_app/organizer/payments_sign_in_tile.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_payments/parts/host_organizer_bill_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Payments and billing in two groups. Guests pay you: one connection card
/// per provider the organizer can connect, best fit first, the refunds
/// the organizer owes and makes by hand, this month's sales, and the other
/// ways guests can pay in that country. What you pay Catch: the latest
/// bill's status, the plan and the bills. Status only: the app shows no Catch prices and no way to pay Catch or
/// buy a plan (App Store guideline 3.1.3(f)); bills and plans are handled on
/// the web.
class OrganizerPaymentsBody extends StatelessWidget {
  const OrganizerPaymentsBody({
    super.key,
    required this.state,
    required this.onAction,
    required this.onConnection,
    this.keyConnection,
    this.onConfirmRefund,
  });

  final OrganizerPaymentsState state;
  final ValueChanged<OrganizerPaymentsAction> onAction;

  /// The connect entry point every connection card sends its commands to,
  /// with its provider (#2955).
  final void Function(
    CatalogPaymentProvider provider,
    HostPaymentConnectionAction action,
  )
  onConnection;

  /// Records a refund the organizer already made in their own payment
  /// dashboard, after they confirm it in a dialog.
  final ValueChanged<OrganizerRefund>? onConfirmRefund;

  /// Builds the connection card of each provider in [state] that connects
  /// by key; none shows without it.
  final Widget Function(OrganizerKeyPaymentProvider provider)? keyConnection;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!state.isOwner) {
      return CatchPageBody.screen(
        children: [
          CatchNotice.inline(
            title: l10n.hostOrganizerPaymentsOwnerOnlyTitle,
            body: l10n.hostOrganizerPaymentsOwnerOnlyBody,
            tone: CatchNoticeTone.neutral,
            icon: CatchIcons.locked,
          ),
        ],
      );
    }
    final bills = state.bills;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final sales = state.sales;
    String money(int minor) =>
        hostSalesMoney(locale, state.currencyCode, minor);
    final figures = CatchStack(
      gap: CatchStackGap.none,
      children: [
        CatchText(
          money(sales?.netMinor ?? 0),
          key: const ValueKey<String>('payments-sales-net'),
          variant: CatchTextVariant.displaySm,
          numeric: true,
        ),
        CatchText(
          l10n.hostSalesEntryNote(
            tickets: sales?.placeCount ?? 0,
            refunded: money(sales?.refundedMinor ?? 0),
          ),
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
    // This month's own sales so far: the net that reached the organizer's
    // account, tickets and refunds, and the way into Sales. The organizer's
    // money, never Catch's charges.
    // The refunds the organizer owes guests and makes by hand, because the
    // payment's provider has no refund API (#2718): each in its own currency,
    // what it was for and how long it has waited. Mark refunded records one
    // only after the organizer confirms they already refunded the guest; the
    // guest sees the refund from then on.
    String refundMoney(OrganizerRefund refund) =>
        hostSalesMoney(locale, refund.currency, refund.amountMinor);
    Future<void> confirmRefund(OrganizerRefund refund) async {
      final record = onConfirmRefund;
      if (record == null) return;
      final confirmed = await showCatchAdaptiveDialog<bool>(
        context: context,
        title: l10n.hostOrganizerRefundConfirmTitle(
          amount: refundMoney(refund),
        ),
        message: l10n.hostOrganizerRefundConfirmBody,
        actions: [
          CatchDialogAction(label: l10n.hostOrganizerCancel, value: false),
          CatchDialogAction(
            label: l10n.hostOrganizerRefundMarkRefunded,
            value: true,
            isDefault: true,
          ),
        ],
      );
      if (confirmed == true) record(refund);
    }

    final confirmingRefund = state.confirmingRefundId != null;
    // The how-to sits under the rows: a section's note is a one-line label
    // at the title's end, too short for it.
    final refundsToMake = CatchStack(
      key: const ValueKey<String>('payments-refunds'),
      children: [
        CatchSection(
          title: l10n.hostOrganizerRefundsTitle,
          children: [
            for (final refund in state.refunds ?? const <OrganizerRefund>[])
              CatchIndexRow(
                key: ValueKey<String>('payments-refund-${refund.paymentId}'),
                title: refundMoney(refund),
                subtitle: switch (refund.source) {
                  OrganizerRefundSource.publicEvent =>
                    l10n.hostOrganizerRefundSourcePublicEvent,
                  OrganizerRefundSource.offer =>
                    l10n.hostOrganizerRefundSourceOffer,
                  OrganizerRefundSource.form =>
                    l10n.hostOrganizerRefundSourceForm,
                },
                meta: l10n.hostOrganizerRefundDue(
                  days: refund.daysDueAt(state.now),
                ),
                density: CatchIndexRowSize.regular,
                onTap: null,
                end: CatchRowEnd.action(
                  label: l10n.hostSaleRefunded,
                  semanticLabel: l10n.hostOrganizerRefundMarkRefunded,
                  onPressed: confirmingRefund || onConfirmRefund == null
                      ? null
                      : () => confirmRefund(refund),
                ),
              ),
          ],
        ),
        CatchText(
          l10n.hostOrganizerRefundsNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
    final salesTile = CatchSurface(
      key: const ValueKey<String>('payments-sales'),
      child: CatchStack(
        children: [
          CatchText(
            l10n.hostSalesEntryKicker(
              month: DateFormat.MMMM(locale).format(state.now),
            ),
            variant: CatchTextVariant.labelKicker,
          ),
          if (sales == null && state.salesFailed)
            CatchNotice.inline(
              key: const ValueKey<String>('payments-sales-unreadable'),
              body: l10n.hostSalesFailed,
              tone: CatchNoticeTone.warning,
              action: CatchNoticeAction(
                label: l10n.hostOrganizerRetry,
                onPressed: () => onAction(OrganizerPaymentsAction.retrySales),
              ),
            )
          else if (sales == null)
            CatchSkeleton.content(child: figures)
          else if (sales.paymentCount == 0 && sales.refundedMinor == 0)
            CatchText(
              l10n.hostSalesEntryNone,
              key: const ValueKey<String>('payments-sales-none'),
              variant: CatchTextVariant.titleRow,
            )
          else
            figures,
          CatchStack(
            direction: CatchStackDirection.row,
            children: [
              CatchButton(
                key: const ValueKey<String>('payments-sales-open'),
                label: l10n.hostSalesEntryAction,
                variant: CatchButtonVariant.secondary,
                size: CatchButtonSize.sm,
                trailing: CatchIcon(CatchIcons.forward),
                onPressed: () => onAction(OrganizerPaymentsAction.sales),
              ),
            ],
          ),
        ],
      ),
    );
    // The account at the market's provider that onboards it on its own
    // hosted pages (Stripe Connect): where it stands, read from the
    // provider, and the commands that open or resume onboarding and read it
    // again. The state holds one such account, so one card shows it.
    final onboarding = state.providers
        .where(
          (provider) =>
              hostPaymentConnectPath(provider) ==
              HostPaymentConnectPath.onboarding,
        )
        .firstOrNull;
    final Widget? onboardingCard;
    if (onboarding == null) {
      onboardingCard = null;
    } else {
      final connection = state.connectionOf(onboarding);
      final error = state.onboardedError;
      final pending = state.onboardedPending;
      final keyPrefix = 'payments-${onboarding.name}';
      final title = l10n.hostPaymentConnectionAccountTitle(
        providerLabel: onboarding.label,
      );
      void send(HostPaymentConnectionAction action) =>
          onConnection(onboarding, action);
      onboardingCard = switch (connection) {
        null when error == null => HostConnectionCard.loading(title: title),
        null => CatchNotice.inline(
          key: ValueKey<String>('$keyPrefix-unreadable'),
          body: l10n.hostPageProofFailed,
          tone: CatchNoticeTone.warning,
          action: CatchNoticeAction(
            label: l10n.hostOrganizerRetry,
            onPressed: () => send(HostPaymentConnectionAction.retry),
          ),
        ),
        final connection => HostConnectionCard(
          key: ValueKey<String>('$keyPrefix-card'),
          title: title,
          status: paymentsConnectionStatus(connection),
          statusLabel: paymentsConnectionLabel(l10n, connection),
          lines: [
            connection == HostPaymentConnectionState.ready
                ? l10n.hostOrganizerPaymentAccountReadyBody(
                    providerLabel: onboarding.label,
                  )
                : l10n.hostOrganizerPaymentAccountConnectBody(
                    providerLabel: onboarding.label,
                  ),
          ],
          warnings: [if (error != null) l10n.hostPageProofFailed],
          // Onboarding opens, or resumes where the organizer left it, until
          // the provider reports the account ready.
          command: connection == HostPaymentConnectionState.ready
              ? null
              : HostConnectionCommand(
                  id: '$keyPrefix-connect',
                  label: l10n.hostKeyConnectionConnect(
                    provider: onboarding.label,
                  ),
                  opensBrowser: true,
                  running: pending,
                  onPressed: () => send(
                    connection == HostPaymentConnectionState.notConnected
                        ? HostPaymentConnectionAction.connect
                        : HostPaymentConnectionAction.reconnect,
                  ),
                ),
          quietCommands: [
            if (connection != HostPaymentConnectionState.notConnected)
              HostConnectionCommand(
                id: '$keyPrefix-refresh',
                label: l10n.hostOrganizerPaymentAccountRefresh,
                running:
                    pending && connection == HostPaymentConnectionState.ready,
                onPressed: pending
                    ? null
                    : () => send(HostPaymentConnectionAction.refresh),
              ),
          ],
        ),
      };
    }
    final methods = state.collectionMethods;
    final rail = state.transferRail;
    final transfer = methods?.localTransfer;
    final transferOn =
        transfer != null && transfer.enabled && transfer.rail == rail?.name;
    String? onOff(bool on) => methods == null
        ? null
        : on
        ? l10n.hostsHostOrganizerEditTabValueOn
        : l10n.hostsHostOrganizerEditTabValueOff;
    // What works in the organizer's country beside a provider, and what
    // refunds follow. All of it is saved with the event defaults.
    final guestMethods = CatchSection(
      children: [
        if (rail != null)
          CatchIndexRow(
            key: const ValueKey<String>('payments-row-transfer'),
            title: rail.label,
            subtitle: transferOn && transfer.payee != null
                ? (rail.payeeIsQr
                      ? transferQrOwner(transfer.payee!) ??
                            l10n.hostPaymentsTransferNote
                      : transfer.payee)
                : l10n.hostPaymentsTransferNote,
            density: CatchIndexRowSize.regular,
            end: CatchRowEnd.value(onOff(transferOn)),
            onTap: () => onAction(OrganizerPaymentsAction.guestMethods),
          ),
        CatchIndexRow(
          key: const ValueKey<String>('payments-row-link'),
          title: l10n.hostsEventDefaultsPaymentLink,
          subtitle: l10n.hostPaymentsLinkNote,
          density: CatchIndexRowSize.regular,
          end: CatchRowEnd.value(onOff(methods?.paymentLink.enabled ?? false)),
          onTap: () => onAction(OrganizerPaymentsAction.guestMethods),
        ),
        CatchIndexRow(
          key: const ValueKey<String>('payments-row-refunds'),
          title: l10n.hostOrganizerSetUpRefunds,
          subtitle: l10n.hostOrganizerSetUpRefundsNote,
          density: CatchIndexRowSize.regular,
          end: const CatchRowEnd.opens(),
          onTap: () => onAction(OrganizerPaymentsAction.refunds),
        ),
      ],
    );
    return CatchPageBody.screen(
      children: [
        CatchSection(
          key: const ValueKey<String>('payments-in'),
          title: l10n.hostPaymentsInTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchStack(
              children: [
                for (final provider in state.providers)
                  ?switch (hostPaymentConnectPath(provider)) {
                    HostPaymentConnectPath.signIn => PaymentsSignInTile(
                      provider: provider,
                      state: state,
                      onConnection: onConnection,
                    ),
                    HostPaymentConnectPath.secretKey => switch ((
                      keyConnection,
                      hostKeyPaymentProvider(provider),
                    )) {
                      (final card?, final keyProvider?) => card(keyProvider),
                      _ => null,
                    },
                    HostPaymentConnectPath.onboarding => onboardingCard,
                    HostPaymentConnectPath.none => null,
                  },
                // With no provider to connect, these are how guests pay.
                if (state.providers.isEmpty) guestMethods,
                // Refunds that cannot be read are guests waiting on money, so the
                // owner sees why and can retry; while loading or empty nothing shows.
                if (state.refunds == null && state.refundsError != null)
                  CatchNotice.inline(
                    key: const ValueKey<String>('payments-refunds-unreadable'),
                    body: l10n.hostOrganizerRefundsFailed,
                    tone: CatchNoticeTone.warning,
                    action: CatchNoticeAction(
                      label: l10n.hostOrganizerRetry,
                      onPressed: () =>
                          onAction(OrganizerPaymentsAction.retryRefunds),
                    ),
                  )
                else if (state.refunds?.isNotEmpty ?? false) ...[
                  refundsToMake,
                  if (state.refundsError != null)
                    CatchNotice.inline(
                      key: const ValueKey<String>('payments-refunds-failed'),
                      body: l10n.hostOrganizerRefundFailed,
                      tone: CatchNoticeTone.warning,
                    ),
                ],
                salesTile,
                if (state.providers.isNotEmpty) guestMethods,
              ],
            ),
          ],
        ),
        CatchSection(
          key: const ValueKey<String>('payments-out'),
          title: l10n.hostPaymentsOutTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchStack(
              children: [
                if (state.billsError != null && bills == null)
                  CatchNotice.inline(
                    body: l10n.hostOrganizerBillsFailed,
                    tone: CatchNoticeTone.warning,
                    action: CatchNoticeAction(
                      label: l10n.hostOrganizerRetry,
                      onPressed: () =>
                          onAction(OrganizerPaymentsAction.retryBills),
                    ),
                  )
                else if (bills == null)
                  CatchSkeleton.content(
                    child: _CurrentBillCard(
                      bill: null,
                      currencyCode: state.currencyCode,
                      now: state.now,
                    ),
                  )
                else
                  _CurrentBillCard(
                    bill: state.currentBill,
                    currencyCode: state.currencyCode,
                    now: state.now,
                  ),
                CatchSurface(
                  key: const ValueKey<String>('payments-plan'),
                  child: CatchStack(
                    children: [
                      CatchText(
                        l10n.hostOrganizerPlanTitle,
                        variant: CatchTextVariant.titleRow,
                      ),
                      ?_TrialStatusLine.of(state.trial),
                      _PlanStatusLine(plan: state.plan),
                    ],
                  ),
                ),
                // The card above already says when there is no bill yet.
                if (bills != null && bills.isNotEmpty)
                  CatchSection(
                    children: [
                      for (final bill in bills)
                        HostOrganizerBillRow(
                          bill: bill,
                          currencyCode: state.currencyCode,
                          now: state.now,
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Where the free trial stands, as neutral status text: days left, the day
/// it starts or the day it ended. It never shows a price or a purchase prompt
/// (App Store guideline 3.1.3(f)); nothing is gated when the trial ends.
class _TrialStatusLine extends StatelessWidget {
  const _TrialStatusLine(this.trial);

  /// Null when there is nothing to say: no trial, unknown terms or no status.
  static _TrialStatusLine? of(HostTrialStatus? trial) => switch (trial?.state) {
    HostTrialState.notStarted ||
    HostTrialState.scheduled ||
    HostTrialState.active ||
    HostTrialState.ended => _TrialStatusLine(trial!),
    _ => null,
  };

  final HostTrialStatus trial;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String day(DateTime? date) =>
        date == null ? '' : DateFormat.yMMMd(locale).format(date);
    final daysLeft = trial.daysLeft;
    final (title, body) = switch (trial.state) {
      HostTrialState.active when daysLeft != null => (
        l10n.hostOrganizerTrialActive(days: daysLeft),
        l10n.hostOrganizerTrialActiveBody(date: day(trial.endsAt)),
      ),
      HostTrialState.scheduled => (
        l10n.hostOrganizerTrialScheduled(date: day(trial.startsAt)),
        null,
      ),
      HostTrialState.ended => (
        l10n.hostOrganizerTrialEnded(date: day(trial.endsAt)),
        null,
      ),
      _ => (l10n.hostOrganizerTrialNotStarted, null),
    };
    return CatchStack(
      key: const ValueKey<String>('payments-trial-status'),
      gap: CatchStackGap.none,
      children: [
        CatchText(title),
        if (body != null)
          CatchText(
            body,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}

/// Which plan the organizer is on, as neutral status. Tools-only is chosen and
/// paid on the web; the app never shows its price or a way to buy it (App
/// Store guideline 3.1.3(f)).
class _PlanStatusLine extends StatelessWidget {
  const _PlanStatusLine({required this.plan});

  final HostPlanStatus plan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String day(DateTime? date) =>
        date == null ? '' : DateFormat.yMMMd(locale).format(date);
    final toolsOnly =
        plan.kind == HostPlanKind.toolsOnly &&
        plan.state == HostPlanState.active;
    final endsAt = plan.endsAt;
    final text = !toolsOnly
        ? l10n.hostOrganizerPlanTicketing
        : endsAt != null
        ? l10n.hostOrganizerPlanToolsOnlyUntil(date: day(endsAt))
        : plan.startsAt != null && plan.startsAt!.isAfter(DateTime.now())
        ? l10n.hostOrganizerPlanToolsOnlyFrom(date: day(plan.startsAt))
        : l10n.hostOrganizerPlanToolsOnly;
    return CatchText(
      text,
      key: const ValueKey<String>('payments-plan-status'),
      variant: CatchTextVariant.bodySmall,
      tone: CatchTextTone.secondary,
    );
  }
}

/// The newest Catch bill, as status only: the period, whether it is due,
/// overdue or settled, and the sales it was on. Only a bill to pay takes the
/// courts spotlight; anything else is a quiet card. Catch's
/// charges, the cap and paying stay off the app (App Store guideline
/// 3.1.3(f)); the bill and its invoice reach the host by email.
class _CurrentBillCard extends StatelessWidget {
  const _CurrentBillCard({
    required this.bill,
    required this.currencyCode,
    required this.now,
  });

  final HostOrganizerBill? bill;
  final String currencyCode;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final money = hostOrganizerMoney(locale, currencyCode);
    final bill = this.bill;
    final dueAt = bill?.dueAt;
    final day = DateFormat.MMMMd(locale);
    final status = switch (bill?.status) {
      null => l10n.hostOrganizerBillSpotlightNone,
      HostOrganizerBillStatus.sent
          when bill!.isOverdueAt(now) && dueAt != null =>
        l10n.hostOrganizerBillSpotlightOverdue(date: day.format(dueAt)),
      HostOrganizerBillStatus.sent when dueAt != null =>
        l10n.hostOrganizerBillSpotlightDue(date: day.format(dueAt)),
      HostOrganizerBillStatus.sent => l10n.hostOrganizerBillDue,
      HostOrganizerBillStatus.paid => l10n.hostOrganizerBillPaid,
      HostOrganizerBillStatus.writtenOff ||
      HostOrganizerBillStatus.free => l10n.hostOrganizerBillSpotlightSettled,
    };
    final toPay = bill?.status == HostOrganizerBillStatus.sent;
    return CatchSurface(
      key: const ValueKey<String>('payments-bill'),
      block: toPay ? CatchSurfaceBlock.spotlight : CatchSurfaceBlock.tile,
      color: toPay ? CatchSurfaceColor.courts : null,
      child: CatchStack(
        children: [
          CatchText(
            bill == null
                ? l10n.hostOrganizerBillKickerNone
                : l10n.hostOrganizerBillKicker(
                    month: hostOrganizerBillPeriodLabel(bill, locale),
                  ),
            variant: CatchTextVariant.labelKicker,
          ),
          CatchText(
            status,
            key: const ValueKey<String>('payments-bill-status'),
            variant: toPay
                ? CatchTextVariant.displaySection
                : CatchTextVariant.titleRow,
          ),
          CatchText(
            bill == null
                ? l10n.hostOrganizerBillNoneNote
                : bill.status == HostOrganizerBillStatus.sent
                ? l10n.hostOrganizerBillEmailedBody(
                    sales: money.format(
                      currencyMajorUnits(bill.salesMinor, currencyCode),
                    ),
                  )
                : l10n.hostOrganizerBillBody(
                    sales: money.format(
                      currencyMajorUnits(bill.salesMinor, currencyCode),
                    ),
                  ),
            variant: CatchTextVariant.bodySmall,
          ),
        ],
      ),
    );
  }
}
