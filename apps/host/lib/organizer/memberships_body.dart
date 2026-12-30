import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/memberships_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/parts/host_membership_plan_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    final program = state.program;
    if (program == null) {
      return switch (state.error) {
        null => const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        ),
        final error => CatchLocalizedErrorState(
          error,
          title: l10n.loadFailedYourMemberships,
          context: AppErrorContext.payments,
          onRetry: () => onAction(OrganizerMembershipsAction.retry),
        ),
      };
    }
    final pending = state.pending;
    final paused = program.billingPause.isPausedOrPausing;
    final unavailable = program.unavailableReason;
    return CatchPageBody.screen(
      children: [
        HostConnectionCard(
          title: l10n.hostMembershipsProgramTitle,
          status: program.enabled
              ? HostConnectionStatus.connected
              : HostConnectionStatus.notConnected,
          statusLabel: !program.enabled
              ? l10n.hostMembershipsProgramOff
              : program.testMode
              ? l10n.hostMembershipsProgramTestMode
              : l10n.hostMembershipsProgramLive,
          lines: [
            l10n.hostMembershipsIntroBody(
              providerLabel: signInPaymentProvider.label,
            ),
          ],
          command: program.canEnable
              ? HostConnectionCommand(
                  id: 'host-memberships-enable',
                  label: l10n.hostMembershipsEnable,
                  running: pending,
                  onPressed: () => onAction(OrganizerMembershipsAction.enable),
                )
              : null,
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
          whenEmpty: CatchEmptyReason.firstUse(
            title: l10n.emptyMembershipsPlansTitle,
            action: CatchEmptyAction(
              label: l10n.hostMembershipsNewPlan,
              onPressed: () => onAction(OrganizerMembershipsAction.newPlan),
            ),
          ),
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
