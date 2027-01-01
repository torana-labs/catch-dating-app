import 'package:catch_host_app/organizer/memberships_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/parts/host_membership_plan_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Memberships: the plans, who pays for them and where the money goes, then
/// what the programme does. While it is off, the programme leads, since
/// turning it on comes first.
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
    return CatchDataBody<OrganizerMembershipsState>(
      data: state.program != null
          ? CatchData.ready(state)
          : state.error == null
          ? const CatchData.loading()
          : CatchData.failed(
              CatchErrorState(
                title: l10n.hostOrganizerMembershipsFailed,
                message: l10n.hostPeopleMessagesErrorBody,
                retryLabel: l10n.hostOrganizerRetry,
                onRetry: () => onAction(OrganizerMembershipsAction.retry),
              ),
            ),
      sample: _sample,
      sectionsBuilder: (state) {
        final program = state.program!;
        final pending = state.pending;
        final paused = program.billingPause.isPausedOrPausing;
        final unavailable = program.unavailableReason;
        final noPlans = state.activePlans.isEmpty;
        // With no plan and no member there is nobody to count and no billing to
        // pause.
        final running =
            program.enabled &&
            (!noPlans ||
                program.memberCount > 0 ||
                program.billingPause != HostMembershipBillingPauseState.active);
        final payouts = program.collectsOnOwnAccount
            ? l10n.hostMembershipsPaymentAccountTitle(
                providerLabel: signInPaymentProvider.label,
              )
            : l10n.hostMembershipsPayoutTitle;
        // One command at a time: a second would start from what the first is
        // about to change.
        void act(OrganizerMembershipsAction action) {
          if (!pending) onAction(action);
        }

        final about = HostMembershipProgramCard(
          program: program,
          onEnable: () => act(OrganizerMembershipsAction.enable),
          pending: pending,
        );
        return [
          if (!program.enabled) ...[
            if (state.failure case final error?)
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.payments,
              ),
            about,
          ],
          if (unavailable != null || !program.feeConfigured)
            CatchNotice.inline(
              key: const ValueKey<String>('host-memberships-unavailable'),
              title: l10n.hostMembershipsUnavailableTitle,
              body: _unavailableBody(l10n, unavailable),
              tone: CatchNoticeTone.neutral,
              icon: CatchIcons.info,
            ),
          if (noPlans)
            CatchEmptyState(
              icon: CatchIcons.membership,
              title: l10n.hostMembershipsFirstPlanTitle,
              message: l10n.hostMembershipsFirstPlanBody,
              actions: [
                CatchButton(
                  key: const ValueKey<String>('host-memberships-new-plan'),
                  label: l10n.hostMembershipsNewPlan,
                  onPressed: () => act(OrganizerMembershipsAction.newPlan),
                ),
              ],
            )
          else
            CatchSection(
              title: l10n.hostMembershipsPlansTitle,
              action: CatchSectionAction(
                label: l10n.hostMembershipsNewPlan,
                onPressed: () => act(OrganizerMembershipsAction.newPlan),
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
                    onTap: () {
                      if (!pending) onOpenPlan(plan);
                    },
                  ),
              ],
            ),
          CatchSection(
            children: [
              if (program.routeAccountReady)
                CatchFactRow(
                  key: const ValueKey<String>(
                    'host-memberships-payout-readiness',
                  ),
                  label: payouts,
                  value: l10n.hostMembershipsPayoutReady,
                )
              else
                CatchLinkRow(
                  key: const ValueKey<String>(
                    'host-memberships-payout-readiness',
                  ),
                  title: payouts,
                  value: l10n.hostMembershipsPayoutNotReady,
                  onTap: () =>
                      onAction(OrganizerMembershipsAction.setUpPayouts),
                ),
              if (running)
                CatchFactRow(
                  label: l10n.hostMembershipsMemberCount,
                  value: '${program.memberCount}',
                ),
              if (program.enabled)
                if (state.failure case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.payments,
                  ),
              if (running)
                CatchLinkRow(
                  key: const ValueKey<String>('host-memberships-billing-pause'),
                  title: paused
                      ? l10n.hostMembershipsResumeBilling
                      : l10n.hostMembershipsPauseBilling,
                  support: switch (program.billingPause) {
                    HostMembershipBillingPauseState.pausing =>
                      l10n.hostMembershipsBillingPausing,
                    HostMembershipBillingPauseState.paused =>
                      l10n.hostMembershipsBillingPaused,
                    HostMembershipBillingPauseState.resuming =>
                      l10n.hostMembershipsBillingResuming,
                    HostMembershipBillingPauseState.active =>
                      l10n.hostMembershipsPauseBillingBody,
                  },
                  onTap: () => act(
                    paused
                        ? OrganizerMembershipsAction.resumeBilling
                        : OrganizerMembershipsAction.pauseBilling,
                  ),
                ),
            ],
          ),
          if (program.enabled) about,
        ];
      },
    );
  }

  static const _sample = OrganizerMembershipsState(
    program: HostMembershipProgramView(
      enabled: true,
      testMode: false,
      billingPause: HostMembershipBillingPauseState.active,
      memberCount: 20,
      routeAccountReady: true,
      feeConfigured: true,
      exists: true,
    ),
    plans: [
      HostMembershipPlan(
        id: 'sample',
        organizerId: 'sample',
        name: CatchSkeleton.sampleRecordTitle,
        description: '',
        status: HostMembershipPlanStatus.published,
        monthlyPriceInPaise: 100000,
        annualPriceInPaise: null,
        memberCap: null,
        activeMemberCount: 20,
        trialDays: 0,
        benefits: [],
        perks: [],
        maxUpcomingMemberPricedBookings: null,
        sortOrder: 0,
        revision: 0,
      ),
    ],
  );
}

/// What the programme does and whether it is on, with Turn on memberships
/// when it can be.
class HostMembershipProgramCard extends StatelessWidget {
  const HostMembershipProgramCard({
    super.key,
    required this.program,
    required this.onEnable,
    this.pending = false,
  });

  final HostMembershipProgramView program;

  /// Null while a command runs.
  final VoidCallback? onEnable;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSurface(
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
                  onPressed: onEnable,
                ),
              ],
            ),
        ],
      ),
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
