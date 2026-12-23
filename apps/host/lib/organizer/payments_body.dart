import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/parts/host_organizer_bill_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Payments and billing in board order: one connection card per provider
/// the organizer's market offers, in catalog order, the refunds the
/// organizer owes and makes by hand, the latest Catch bill's status, the
/// plan, the bills and what to set up. Status only: the app shows no Catch prices and no way to pay Catch or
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
          if (sales == null) CatchSkeleton.content(child: figures) else figures,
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
      final title = CatchText(
        l10n.hostPaymentConnectionAccountTitle(providerLabel: onboarding.label),
        variant: CatchTextVariant.titleRow,
      );
      void send(HostPaymentConnectionAction action) =>
          onConnection(onboarding, action);
      final status = pending
          ? CatchButtonStatus.loading
          : CatchButtonStatus.idle;
      // Onboarding opens, or resumes where the organizer left it, until the
      // provider reports the account ready.
      final onboard =
          connection == null || connection == HostPaymentConnectionState.ready
          ? null
          : CatchButton(
              key: ValueKey<String>('$keyPrefix-connect'),
              label: l10n.hostKeyConnectionConnect(provider: onboarding.label),
              size: CatchButtonSize.sm,
              trailing: CatchIcon(CatchIcons.openExternal),
              status: status,
              onPressed: pending
                  ? null
                  : () => send(
                      connection == HostPaymentConnectionState.notConnected
                          ? HostPaymentConnectionAction.connect
                          : HostPaymentConnectionAction.reconnect,
                    ),
            );
      final check =
          connection == null ||
              connection == HostPaymentConnectionState.notConnected
          ? null
          : CatchButton(
              key: ValueKey<String>('$keyPrefix-refresh'),
              label: l10n.hostOrganizerPaymentAccountRefresh,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              status: onboard == null ? status : CatchButtonStatus.idle,
              onPressed: pending
                  ? null
                  : () => send(HostPaymentConnectionAction.refresh),
            );
      onboardingCard = switch (connection) {
        null when error == null => CatchSkeleton.content(
          child: CatchSurface(child: title),
        ),
        null => CatchNotice.inline(
          key: ValueKey<String>('$keyPrefix-unreadable'),
          body: l10n.hostPageProofFailed,
          tone: CatchNoticeTone.warning,
          action: CatchNoticeAction(
            label: l10n.hostOrganizerRetry,
            onPressed: () => send(HostPaymentConnectionAction.retry),
          ),
        ),
        final connection => CatchSurface(
          key: ValueKey<String>('$keyPrefix-card'),
          child: CatchStack(
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                justify: CatchStackJustify.between,
                align: CatchStackAlign.center,
                children: [
                  Flexible(child: title),
                  switch (connection) {
                    HostPaymentConnectionState.ready => CatchBadge(
                      label: l10n.hostOrganizerPaymentAccountConnected,
                      tone: CatchBadgeTone.success,
                      dot: true,
                    ),
                    HostPaymentConnectionState.connecting => CatchBadge(
                      label: l10n.hostOrganizerPaymentAccountConnecting,
                      tone: CatchBadgeTone.warning,
                      dot: true,
                    ),
                    HostPaymentConnectionState.needsReconnect => CatchBadge(
                      label: l10n.hostOrganizerPaymentAccountNeedsReconnect,
                      tone: CatchBadgeTone.warning,
                      dot: true,
                    ),
                    HostPaymentConnectionState.notConnected => CatchBadge(
                      label: l10n.hostPaymentConnectionNotConnected,
                      dot: true,
                    ),
                  },
                ],
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                wrap: true,
                children: [?onboard, ?check],
              ),
              if (error != null)
                CatchNotice.inline(
                  body: l10n.hostPageProofFailed,
                  tone: CatchNoticeTone.warning,
                ),
            ],
          ),
        ),
      };
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        for (final provider in state.providers)
          ?switch (hostPaymentConnectPath(provider)) {
            HostPaymentConnectPath.signIn => _SignInTile(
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
            // A provider the app cannot connect yet: its name and where it
            // stands, with no command.
            HostPaymentConnectPath.none => CatchSurface(
              key: ValueKey<String>('payments-${provider.name}-card'),
              child: CatchStack(
                children: [
                  CatchStack(
                    direction: CatchStackDirection.row,
                    justify: CatchStackJustify.between,
                    align: CatchStackAlign.center,
                    children: [
                      Flexible(
                        child: CatchText(
                          l10n.hostPaymentConnectionAccountTitle(
                            providerLabel: provider.label,
                          ),
                          variant: CatchTextVariant.titleRow,
                        ),
                      ),
                      CatchBadge(
                        label: l10n.hostPaymentConnectionNotConnected,
                        dot: true,
                      ),
                    ],
                  ),
                  CatchText(
                    l10n.hostPaymentConnectionNotInApp(
                      providerLabel: provider.label,
                    ),
                    variant: CatchTextVariant.bodySmall,
                  ),
                ],
              ),
            ),
          },
        // Refunds that cannot be read are guests waiting on money, so the
        // owner sees why and can retry; while loading or empty nothing shows.
        if (state.refunds == null && state.refundsError != null)
          CatchNotice.inline(
            key: const ValueKey<String>('payments-refunds-unreadable'),
            body: l10n.hostOrganizerRefundsFailed,
            tone: CatchNoticeTone.warning,
            action: CatchNoticeAction(
              label: l10n.hostOrganizerRetry,
              onPressed: () => onAction(OrganizerPaymentsAction.retryRefunds),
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
        if (state.billsError != null && bills == null)
          CatchNotice.inline(
            body: l10n.hostOrganizerBillsFailed,
            tone: CatchNoticeTone.warning,
            action: CatchNoticeAction(
              label: l10n.hostOrganizerRetry,
              onPressed: () => onAction(OrganizerPaymentsAction.retryBills),
            ),
          )
        else if (bills == null)
          CatchSkeleton.content(
            child: _BillSpotlight(
              bill: null,
              currencyCode: state.currencyCode,
              now: state.now,
            ),
          )
        else
          _BillSpotlight(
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
        CatchSection(
          title: l10n.hostOrganizerBillsTitle,
          empty: bills == null ? null : l10n.hostOrganizerBillsEmpty,
          children: [
            for (final bill in bills ?? const <HostOrganizerBill>[])
              HostOrganizerBillRow(
                bill: bill,
                currencyCode: state.currencyCode,
                now: state.now,
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostOrganizerSetUpTitle,
          children: [
            // The sign-in provider's account, and the command that fits
            // where it stands.
            for (final provider in state.providers)
              if (hostPaymentConnectPath(provider) ==
                  HostPaymentConnectPath.signIn)
                CatchIndexRow(
                  key: ValueKey<String>('payments-row-${provider.name}'),
                  title: l10n.hostPaymentConnectionAccountTitle(
                    providerLabel: provider.label,
                  ),
                  subtitle:
                      state.connectionOf(provider) ==
                          HostPaymentConnectionState.ready
                      ? state.readyConnection?.accountId
                      : l10n.hostOrganizerSetUpPaymentAccountNote,
                  end: CatchRowEnd.value(
                    state.connectionOf(provider) ==
                            HostPaymentConnectionState.ready
                        ? l10n.hostOrganizerPaymentAccountConnected
                        : l10n.hostOrganizerPaymentAccountNotConnected,
                  ),
                  density: CatchIndexRowSize.regular,
                  onTap:
                      state.connectionPending || state.setup?.available != true
                      ? null
                      : () => onConnection(provider, switch (state.connectionOf(
                          provider,
                        )) {
                          HostPaymentConnectionState.ready =>
                            HostPaymentConnectionAction.disconnect,
                          HostPaymentConnectionState.notConnected ||
                          null => HostPaymentConnectionAction.connect,
                          _ => HostPaymentConnectionAction.reconnect,
                        }),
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
        ),
      ],
    );
  }
}

/// The connection of the provider that connects by sign-in: whether guests
/// can pay the organizer, and the one command that moves it on.
class _SignInTile extends StatelessWidget {
  const _SignInTile({
    required this.provider,
    required this.state,
    required this.onConnection,
  });

  final CatalogPaymentProvider provider;
  final OrganizerPaymentsState state;
  final void Function(CatalogPaymentProvider, HostPaymentConnectionAction)
  onConnection;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final setup = state.setup;
    final connection = state.connectionOf(provider);
    final error = state.connectionError;
    void send(HostPaymentConnectionAction action) =>
        onConnection(provider, action);
    if (setup == null) {
      return error == null
          ? CatchSkeleton.content(
              child: CatchSurface(
                child: CatchText(
                  l10n.hostOrganizerPaymentAccountTitle,
                  variant: CatchTextVariant.titleRow,
                ),
              ),
            )
          : CatchNotice.inline(
              body: l10n.hostOrganizerPaymentAccountFailed(
                providerLabel: provider.label,
              ),
              tone: CatchNoticeTone.warning,
              action: CatchNoticeAction(
                label: l10n.hostOrganizerRetry,
                onPressed: () => send(HostPaymentConnectionAction.retry),
              ),
            );
    }
    final (label, tone) = switch (connection) {
      HostPaymentConnectionState.ready => (
        l10n.hostOrganizerPaymentAccountConnected,
        CatchBadgeTone.success,
      ),
      HostPaymentConnectionState.connecting => (
        l10n.hostOrganizerPaymentAccountConnecting,
        CatchBadgeTone.warning,
      ),
      HostPaymentConnectionState.needsReconnect => (
        l10n.hostOrganizerPaymentAccountNeedsReconnect,
        CatchBadgeTone.warning,
      ),
      HostPaymentConnectionState.notConnected || null => (
        l10n.hostOrganizerPaymentAccountNotConnected,
        CatchBadgeTone.neutral,
      ),
    };
    final pending = state.connectionPending;
    final keyPrefix = 'payments-${provider.name}';
    final CatchButton? button = !setup.available
        ? null
        : switch (connection) {
            HostPaymentConnectionState.ready => CatchButton(
              key: ValueKey<String>('$keyPrefix-refresh'),
              label: l10n.hostOrganizerPaymentAccountRefresh,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              status: pending
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: pending
                  ? null
                  : () => send(HostPaymentConnectionAction.refresh),
            ),
            HostPaymentConnectionState.notConnected || null => CatchButton(
              key: ValueKey<String>('$keyPrefix-connect'),
              label: l10n.hostOrganizerPaymentAccountConnect(
                providerLabel: provider.label,
              ),
              size: CatchButtonSize.sm,
              trailing: CatchIcon(CatchIcons.openExternal),
              status: pending
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: pending
                  ? null
                  : () => send(HostPaymentConnectionAction.connect),
            ),
            _ => CatchButton(
              key: ValueKey<String>('$keyPrefix-reconnect'),
              label: l10n.hostOrganizerPaymentAccountReconnect(
                providerLabel: provider.label,
              ),
              size: CatchButtonSize.sm,
              trailing: CatchIcon(CatchIcons.openExternal),
              status: pending
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: pending
                  ? null
                  : () => send(HostPaymentConnectionAction.reconnect),
            ),
          };
    return CatchSurface(
      key: ValueKey<String>('$keyPrefix-card'),
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            align: CatchStackAlign.center,
            children: [
              Flexible(
                child: CatchText(
                  l10n.hostOrganizerPaymentAccountTitle,
                  variant: CatchTextVariant.titleRow,
                ),
              ),
              CatchBadge(label: label, tone: tone, dot: true),
            ],
          ),
          CatchText(
            !setup.available
                ? l10n.hostOrganizerPaymentAccountUnavailable(
                    providerLabel: provider.label,
                  )
                : connection == HostPaymentConnectionState.ready
                ? l10n.hostOrganizerPaymentAccountReadyBody(
                    providerLabel: provider.label,
                  )
                : setup.authorizationRevoked
                ? l10n.hostOrganizerPaymentAccountRevokedBody(
                    providerLabel: provider.label,
                  )
                : l10n.hostOrganizerPaymentAccountConnectBody(
                    providerLabel: provider.label,
                  ),
            variant: CatchTextVariant.bodySmall,
          ),
          if (button != null)
            CatchStack(direction: CatchStackDirection.row, children: [button]),
          if (error != null)
            CatchNotice.inline(
              body: l10n.hostOrganizerPaymentAccountFailed(
                providerLabel: provider.label,
              ),
              tone: CatchNoticeTone.warning,
            ),
        ],
      ),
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

/// The newest Catch bill in the courts spotlight, as status only: the period,
/// whether it is due, overdue or settled, and the sales it was on. Catch's
/// charges, the cap and paying stay off the app (App Store guideline
/// 3.1.3(f)); the bill and its invoice reach the host by email.
class _BillSpotlight extends StatelessWidget {
  const _BillSpotlight({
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
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: CatchSurfaceColor.courts,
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
            variant: CatchTextVariant.displaySection,
          ),
          CatchText(
            bill == null
                ? l10n.hostOrganizerBillNoneBody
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
