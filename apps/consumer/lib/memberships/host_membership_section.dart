import 'package:catch_consumer_app/memberships/my_memberships_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_checkout.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One membership on My memberships: its plan, price and status, when it
/// renews or ends, how long it has run and what it saved, a notice when
/// billing stopped, and the self-serve actions the server accepts for its
/// status. A prepaid membership also offers paying its next period once the
/// renewal window opens, and says when it opens before then.
class HostMembershipSection extends StatelessWidget {
  const HostMembershipSection({
    super.key,
    required this.row,
    required this.now,
    required this.onAction,
    this.pendingAction,
    this.enabled = true,
    this.renewal,
    this.error,
    this.onRenewal,
  });

  final MyMembershipRow row;
  final DateTime now;
  final ValueChanged<HostMembershipAction> onAction;

  /// The action on its way for this membership: its button spins.
  final HostMembershipAction? pendingAction;

  /// False while another membership's change is on its way.
  final bool enabled;

  /// This membership's prepaid renewal, once the member started one.
  final MembershipRenewal? renewal;

  /// Why the last change or renewal of this membership did not go through.
  final Object? error;

  /// Starts, checks or reopens a prepaid renewal; null offers none.
  final ValueChanged<MembershipRenewalStep>? onRenewal;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final membership = row.membership;
    final periodEnd = membership.currentPeriodEnd;
    final memberSince = membership.memberSince;
    final renewalStep = renewal?.pending;
    final busy = pendingAction != null || !enabled || renewalStep != null;
    final canRenew = membership.renewalAt(now);
    final checkout = canRenew == HostMembershipRenewal.none
        ? null
        : renewal?.checkout;
    final paying = switch (checkout?.state) {
      HostMembershipCheckoutState.creating ||
      HostMembershipCheckoutState.open => true,
      _ => false,
    };
    final renewalUnfinished = switch (checkout?.state) {
      HostMembershipCheckoutState.expired ||
      HostMembershipCheckoutState.failed => true,
      _ => false,
    };
    final opensAt = membership.prepaidRenewalOpensAt;
    final prepaid = membership.billing == HostMembershipBilling.prepaid;
    final currency = membership.currency;
    final providerName = hostMembershipProviderName(l10n, membership.provider);
    final onRenewal = this.onRenewal;
    VoidCallback? renewalPress(MembershipRenewalStep step) => onRenewal == null
        ? null
        : () {
            if (!busy) onRenewal(step);
          };
    final actions = [
      for (final action in HostMembershipAction.values)
        if (membership.availableActions.contains(action)) action,
    ];
    return CatchStack(
      key: ValueKey('host-membership-${membership.id}'),
      children: [
        CatchSection(
          title: membership.planName,
          children: [
            CatchIndexRow(
              title: hostMembershipIntervalPrice(
                l10n,
                membership.priceInPaise,
                membership.interval,
                currency: currency,
              ),
              subtitle: periodEnd != null && membership.isCurrent
                  ? '${switch (membership.status) {
                      HostMembershipStatus.trialing => l10n.membershipsDetailTrialEnds,
                      HostMembershipStatus.canceling => l10n.membershipsDetailEnds,
                      // A pause keeps the end of the period it began in.
                      HostMembershipStatus.paused => periodEnd.isAfter(now) ? l10n.membershipsDetailPaidThrough : l10n.membershipsDetailPausedSince,
                      // A prepaid period does not renew by itself.
                      _ when prepaid => l10n.membershipsDetailPaidThrough,
                      _ => l10n.membershipsDetailRenews,
                    }} ${EventFormatters.longDate(periodEnd)}'
                  : null,
              badge: CatchIndexRowBadge(
                label: hostMembershipStatusLabel(l10n, membership),
                tone: hostMembershipStatusTone(membership.status),
              ),
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
            if (memberSince != null)
              CatchFactRow(
                label: l10n.membershipsDetailMemberSince,
                value: l10n.membershipsDetailMemberSinceValue(
                  date: EventFormatters.longDate(memberSince),
                  days: membership.tenureAt(now).inDays,
                ),
              ),
            CatchIndexRow(
              key: ValueKey('host-membership-saved-${membership.id}'),
              title: l10n.membershipsDetailSaved,
              subtitle: l10n.membershipsDetailSavedBody,
              onTap: null,
              end: CatchRowEnd.value(
                hostMembershipPrice(row.savedInPaise, currency: currency),
              ),
            ),
          ],
        ),
        if (membership.pausedByHost)
          CatchNotice.inline(
            title: l10n.membershipsDetailHostPausedTitle,
            body: l10n.membershipsDetailHostPausedBody,
            tone: CatchNoticeTone.neutral,
            icon: CatchIcons.pause,
          ),
        // A prepaid member whose period ended pays the next one below; the
        // subscription notice says the provider retries by itself.
        if (membership.status == HostMembershipStatus.pastDue)
          prepaid
              ? CatchNotice.inline(
                  key: ValueKey('host-membership-prepaid-due-${membership.id}'),
                  title: l10n.membershipsDetailPrepaidDueTitle,
                  body: l10n.membershipsDetailPrepaidDueBody,
                  tone: CatchNoticeTone.warning,
                  icon: CatchIcons.warning,
                )
              : CatchNotice.inline(
                  title: l10n.membershipsDetailPastDueTitle,
                  body: l10n.membershipsDetailPastDueBody(
                    provider: hostSubscriptionProviderName(
                      membership.provider,
                      currency: currency,
                    ),
                  ),
                  tone: CatchNoticeTone.warning,
                  icon: CatchIcons.warning,
                ),
        if (paying)
          CatchNotice.inline(
            key: ValueKey('host-membership-renew-pending-${membership.id}'),
            title: l10n.membershipsRenewPendingTitle(provider: providerName),
            body: l10n.membershipsRenewPendingBody(provider: providerName),
            icon: CatchIcons.openExternal,
            actions: [
              if (checkout?.authorizationUrl != null)
                CatchNoticeAction(
                  label: l10n.membershipsRenewReopen(provider: providerName),
                  onPressed: renewalPress(MembershipRenewalStep.reopen),
                ),
            ],
          )
        else if (renewalUnfinished)
          CatchNotice.inline(
            key: ValueKey('host-membership-renew-unfinished-${membership.id}'),
            body: l10n.membershipsRenewUnfinished,
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.warning,
          ),
        if (canRenew == HostMembershipRenewal.upcoming && opensAt != null)
          CatchText(
            l10n.membershipsRenewOpensOn(
              date: EventFormatters.longDate(opensAt),
            ),
            key: ValueKey('host-membership-renew-opens-${membership.id}'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.payments),
        if (actions.isNotEmpty || canRenew != HostMembershipRenewal.none)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              if (paying)
                CatchButton(
                  key: ValueKey('host-membership-renew-check-${membership.id}'),
                  label: l10n.membershipsRenewCheckStatus,
                  size: CatchButtonSize.sm,
                  status: renewalStep == MembershipRenewalStep.check
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: renewalPress(MembershipRenewalStep.check),
                )
              else if (canRenew != HostMembershipRenewal.none)
                CatchButton(
                  key: ValueKey('host-membership-renew-${membership.id}'),
                  label: l10n.membershipsActionRenew(
                    price: hostMembershipPrice(
                      membership.priceInPaise,
                      currency: currency,
                    ),
                  ),
                  size: CatchButtonSize.sm,
                  status: renewalStep == MembershipRenewalStep.start
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: canRenew == HostMembershipRenewal.open
                      ? renewalPress(MembershipRenewalStep.start)
                      : null,
                ),
              for (final action in actions)
                CatchButton(
                  key: ValueKey(
                    'host-membership-${action.name}-${membership.id}',
                  ),
                  label: switch (action) {
                    HostMembershipAction.pause => l10n.membershipsActionPause,
                    HostMembershipAction.resume => l10n.membershipsActionResume,
                    HostMembershipAction.cancelAtPeriodEnd =>
                      l10n.membershipsActionCancel,
                  },
                  variant: action == HostMembershipAction.cancelAtPeriodEnd
                      ? CatchButtonVariant.quiet
                      : CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  status: pendingAction == action
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () {
                    if (!busy) onAction(action);
                  },
                ),
            ],
          ),
      ],
    );
  }
}
