import 'package:catch_host_app/organizer/bill_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/parts/host_organizer_bill_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// What the organizer pays the platform: the plan and free trial, the newest bill,
/// then each bill so far. Status only: the app shows none of its prices and no
/// way to pay a bill or buy a plan (App Store guideline 3.1.3(f)); both are
/// handled on the web.
class OrganizerBillBody extends StatelessWidget {
  const OrganizerBillBody({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final OrganizerBillState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bills = state.bills;
    final plan = state.plan;
    final daysLeft = state.trial?.state == HostTrialState.active
        ? state.trial?.daysLeft
        : null;
    return CatchPageBody.screen(
      children: [
        if (plan != null)
          CatchSection(
            title: l10n.hostOrganizerPlanTitle,
            children: [
              CatchIndexRow(
                key: const ValueKey<String>('bill-plan'),
                title: _planName(context, plan),
                subtitle: _trialNote(context),
                end: daysLeft == null
                    ? const CatchRowEnd.none()
                    : CatchRowEnd.value(
                        l10n.hostOrganizerBillTrialLeft(days: daysLeft),
                      ),
                onTap: null,
              ),
            ],
          )
        else if (state.planFailed)
          CatchSection.failed(
            key: const ValueKey<String>('bill-plan-unreadable'),
            title: l10n.hostOrganizerPlanTitle,
            message: l10n.loadFailedYourPlan,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          )
        else
          CatchSection.loading(title: l10n.hostOrganizerPlanTitle, rows: 1),
        if (bills == null && state.error != null)
          CatchSection.failed(
            key: const ValueKey<String>('bill-unreadable'),
            title: l10n.hostOrganizerBillsTitle,
            message: l10n.loadFailedYourBills,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          )
        else if (bills == null)
          CatchSkeleton.content(
            child: OrganizerBillCard(
              bill: null,
              currencyCode: state.currencyCode,
              now: state.now,
            ),
          )
        else ...[
          OrganizerBillCard(
            bill: bills.firstOrNull,
            currencyCode: state.currencyCode,
            now: state.now,
          ),
          // The card above already says when there is no bill yet.
          if (CatchFilled.of(bills) case final bills?)
            CatchSection(
              title: l10n.hostOrganizerBillsTitle,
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
      ],
    );
  }

  /// Tools-only is chosen and paid on the web; here it is only named.
  String _planName(BuildContext context, HostPlanStatus plan) {
    final l10n = context.l10n;
    final day = DateFormat.yMMMd(l10n.localeName);
    final startsAt = plan.startsAt;
    return switch (plan.endsAt) {
      _
          when plan.kind != HostPlanKind.toolsOnly ||
              plan.state != HostPlanState.active =>
        l10n.hostOrganizerPlanTicketing,
      final endsAt? => l10n.hostOrganizerPlanToolsOnlyUntil(
        date: day.format(endsAt),
      ),
      _ when startsAt != null && startsAt.isAfter(state.now) =>
        l10n.hostOrganizerPlanToolsOnlyFrom(date: day.format(startsAt)),
      _ => l10n.hostOrganizerPlanToolsOnly,
    };
  }

  /// Where the free trial stands; null when there is nothing to say. Nothing
  /// stops working when it ends.
  String? _trialNote(BuildContext context) {
    final l10n = context.l10n;
    final trial = state.trial;
    final day = DateFormat.yMMMd(l10n.localeName);
    final startsAt = trial?.startsAt;
    final endsAt = trial?.endsAt;
    return switch (trial?.state) {
      HostTrialState.notStarted => l10n.hostOrganizerTabTrialNotStarted,
      HostTrialState.scheduled when startsAt != null =>
        l10n.hostOrganizerTrialScheduled(date: day.format(startsAt)),
      HostTrialState.active when endsAt != null =>
        l10n.hostOrganizerBillTrialEnds(date: day.format(endsAt)),
      HostTrialState.ended when endsAt != null =>
        l10n.hostOrganizerBillTrialEnded(date: day.format(endsAt)),
      _ => null,
    };
  }
}

/// The newest Catch bill, as status only: the period, whether it is due,
/// overdue or settled, and the sales it was on. Only a bill to pay takes the
/// courts spotlight; anything else is a quiet card. Catch's
/// charges, the cap and paying stay off the app (App Store guideline
/// 3.1.3(f)); the bill and its invoice reach the host by email.
class OrganizerBillCard extends StatelessWidget {
  const OrganizerBillCard({
    super.key,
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
