import 'package:catch_host_app/organizer/memberships_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/parts/host_membership_plan_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Memberships, drawn from the system with no board: the programme and
/// whether it can run, its payouts and billing, then the plans.
class OrganizerMembershipsBody extends StatelessWidget {
  const OrganizerMembershipsBody({
    super.key,
    required this.state,
    required this.currency,
    required this.onAction,
    required this.onOpenPlan,
  });

  final OrganizerMembershipsState state;

  /// The organizer's market currency, which its plans' prices are in.
  final String currency;
  final ValueChanged<OrganizerMembershipsAction> onAction;
  final ValueChanged<HostMembershipPlan> onOpenPlan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.program == null) explained(state.error);
    final program = state.program;
    if (program == null) {
      return CatchPageBody.screen(
        children: [
          if (state.error != null)
            CatchNotice.inline(
              body: l10n.hostOrganizerMembershipsFailed,
              tone: CatchNoticeTone.warning,
              actions: [
                CatchNoticeAction(
                  label: l10n.hostOrganizerRetry,
                  onPressed: () => onAction(OrganizerMembershipsAction.retry),
                ),
              ],
            )
          else
            const CatchLoadingIndicator(),
        ],
      );
    }
    final pending = state.pending;
    final paused = program.billingPause.isPausedOrPausing;
    final unavailable = program.unavailableReason;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchSurface(
          child: CatchStack(
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                justify: CatchStackJustify.between,
                align: CatchStackAlign.center,
                wrap: true,
                children: [
                  CatchText(
                    l10n.hostMembershipsProgramTitle,
                    variant: CatchTextVariant.titleRow,
                  ),
                  CatchBadge(
                    label: !program.enabled
                        ? l10n.hostMembershipsProgramOff
                        : program.testMode
                        ? l10n.hostMembershipsProgramTestMode
                        : l10n.hostMembershipsProgramLive,
                    tone: program.enabled
                        ? CatchBadgeTone.success
                        : CatchBadgeTone.neutral,
                    dot: program.enabled,
                  ),
                ],
              ),
              CatchText(
                l10n.hostMembershipsIntroBody(
                  providerLabel: signInPaymentProvider.label,
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              if (program.canEnable)
                CatchStack(
                  direction: CatchStackDirection.row,
                  children: [
                    CatchButton(
                      key: const ValueKey<String>('host-memberships-enable'),
                      label: l10n.hostMembershipsEnable,
                      size: CatchButtonSize.sm,
                      status: pending
                          ? CatchButtonStatus.loading
                          : CatchButtonStatus.idle,
                      onPressed: pending
                          ? null
                          : () => onAction(OrganizerMembershipsAction.enable),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (unavailable != null || !program.feeConfigured)
          CatchNotice.inline(
            key: const ValueKey<String>('host-memberships-unavailable'),
            title: l10n.hostMembershipsUnavailableTitle,
            body: _unavailableBody(l10n, unavailable),
            tone: CatchNoticeTone.neutral,
            icon: CatchIcons.info,
          ),
        CatchSection(
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('host-memberships-payout-readiness'),
              title: program.collectsOnOwnAccount
                  ? l10n.hostMembershipsPaymentAccountTitle(
                      providerLabel: signInPaymentProvider.label,
                    )
                  : l10n.hostMembershipsPayoutTitle,
              end: CatchRowEnd.value(
                program.routeAccountReady
                    ? l10n.hostMembershipsPayoutReady
                    : l10n.hostMembershipsPayoutNotReady,
              ),
              onTap: !program.routeAccountReady
                  ? () => onAction(OrganizerMembershipsAction.setUpPayouts)
                  : null,
            ),
            if (program.enabled)
              CatchIndexRow(
                title: l10n.hostMembershipsMemberCount,
                end: CatchRowEnd.value('${program.memberCount}'),
                onTap: null,
              ),
            if (program.enabled)
              CatchIndexRow(
                key: const ValueKey<String>('host-memberships-billing-pause'),
                title: paused
                    ? l10n.hostMembershipsResumeBilling
                    : l10n.hostMembershipsPauseBilling,
                subtitle: switch (program.billingPause) {
                  HostMembershipBillingPauseState.pausing =>
                    l10n.hostMembershipsBillingPausing,
                  HostMembershipBillingPauseState.paused =>
                    l10n.hostMembershipsBillingPaused,
                  HostMembershipBillingPauseState.resuming =>
                    l10n.hostMembershipsBillingResuming,
                  HostMembershipBillingPauseState.active =>
                    l10n.hostMembershipsPauseBillingBody,
                },
                icon: paused ? CatchIcons.play : CatchIcons.pause,
                end: const CatchRowEnd.opens(),
                onTap: pending
                    ? null
                    : () => onAction(
                        paused
                            ? OrganizerMembershipsAction.resumeBilling
                            : OrganizerMembershipsAction.pauseBilling,
                      ),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostMembershipsPlansTitle,
          action: CatchSectionAction(
            label: l10n.hostMembershipsNewPlan,
            onPressed: pending
                ? null
                : () => onAction(OrganizerMembershipsAction.newPlan),
          ),
          empty: l10n.hostOrganizerMembershipPlansEmpty,
          children: [
            for (final plan in state.activePlans)
              HostMembershipPlanRow(
                plan: plan,
                price: hostMembershipPlanPriceSummary(
                  l10n,
                  plan,
                  currency: currency,
                ),
                onTap: pending ? null : () => onOpenPlan(plan),
              ),
          ],
        ),
      ],
    );
  }
}

/// The host-facing reason memberships cannot run yet. Servers that predate
/// reasons report only a missing fee configuration.
String _unavailableBody(
  AppLocalizations l10n,
  HostMembershipUnavailableReason? reason,
) => switch (reason) {
  HostMembershipUnavailableReason.notOffered =>
    l10n.hostMembershipsUnavailableNotOffered,
  HostMembershipUnavailableReason.accountNotConnected =>
    l10n.hostMembershipsUnavailableNoAccount,
  HostMembershipUnavailableReason.razorpayNotConnected =>
    l10n.hostMembershipsUnavailableConnectAccount(
      providerLabel: signInPaymentProvider.label,
    ),
  HostMembershipUnavailableReason.razorpayNeedsAttention =>
    l10n.hostMembershipsUnavailableReconnectAccount(
      providerLabel: signInPaymentProvider.label,
    ),
  HostMembershipUnavailableReason.subscriptionsNotEnabled =>
    l10n.hostMembershipsUnavailableSubscriptions(
      providerLabel: signInPaymentProvider.label,
    ),
  HostMembershipUnavailableReason.payoutAccountNotReady =>
    l10n.hostMembershipsUnavailablePayout,
  HostMembershipUnavailableReason.providerUnavailable =>
    l10n.hostMembershipsUnavailableProvider(
      providerLabel: signInPaymentProvider.label,
    ),
  HostMembershipUnavailableReason.termsNotConfigured ||
  HostMembershipUnavailableReason.other ||
  null => l10n.hostMembershipsUnavailableBody,
};
