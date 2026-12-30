import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_pages/memberships/host_membership_join_controller.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_checkout.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the join sheet for one published plan of an organizer whose
/// market prices in [currency].
Future<void> showHostMembershipPlanSheet(
  BuildContext context, {
  required String organizerId,
  required String planId,
  required String currency,
}) => showCatchBottomSheet<void>(
  context: context,
  builder: (_) => HostMembershipPlanSheet(
    organizerId: organizerId,
    planId: planId,
    currency: currency,
  ),
);

/// Plan details and the join flow: choose a billing interval, pay on the
/// provider's hosted page (a mandate for a subscription, the first period
/// for a prepaid plan), then confirm the membership started.
class HostMembershipPlanSheet extends ConsumerWidget {
  const HostMembershipPlanSheet({
    super.key,
    required this.organizerId,
    required this.planId,
    required this.currency,
  });

  final String organizerId;
  final String planId;

  /// The organizer's market currency: the plan's prices are in it unless
  /// the plan carries its own terms.
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = watchPublishedHostMembershipPlansProvider(organizerId);
    return CatchAsyncBoundary<List<HostMembershipPlan>>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      errorContext: AppErrorContext.payments,
      loadingBuilder: (context) => CatchSheet.standard(
        title: context.l10n.membershipsPlansSectionTitle,
        child: const CatchSection.loading(),
      ),
      errorBuilder: (context, _, _, retry) => CatchSheet.standard(
        title: context.l10n.membershipsPlansSectionTitle,
        child: CatchSection.failed(
          message: context.l10n.loadFailedThePlan,
          retryLabel: context.l10n.sharedActionTryAgain,
          onRetry: retry ?? () => ref.invalidate(provider),
        ),
      ),
      builder: (context, plans) {
        final plan = plans.where((plan) => plan.id == planId).firstOrNull;
        if (plan == null) {
          return CatchSheet.standard(
            title: context.l10n.membershipsPlanUnavailableTitle,
            child: CatchText(
              context.l10n.membershipsPlanUnavailableBody,
              tone: CatchTextTone.primary,
            ),
          );
        }
        return HostMembershipJoinSheet(
          plan: plan,
          terms: plan.termsOr(currency),
        );
      },
    );
  }
}

class HostMembershipJoinSheet extends ConsumerStatefulWidget {
  const HostMembershipJoinSheet({
    super.key,
    required this.plan,
    required this.terms,
  });

  final HostMembershipPlan plan;

  /// The plan's currency, billing and provider: a prepaid plan's copy names
  /// its provider, or neutral words, and never a mandate.
  final HostMembershipPlanTerms terms;

  @override
  ConsumerState<HostMembershipJoinSheet> createState() =>
      _HostMembershipJoinSheetState();
}

class _HostMembershipJoinSheetState
    extends ConsumerState<HostMembershipJoinSheet> {
  late HostMembershipInterval _interval = widget.plan.intervals.first;
  HostMembershipCheckout? _checkout;

  Future<void> _start() async {
    final checkout = await HostMembershipJoinController.startMutation.run(
      ref,
      (tx) => tx
          .get(hostMembershipJoinControllerProvider.notifier)
          .start(
            organizerId: widget.plan.organizerId,
            planId: widget.plan.id,
            interval: _interval,
          ),
    );
    if (mounted) setState(() => _checkout = checkout);
  }

  Future<void> _refresh(HostMembershipCheckout checkout) async {
    final next = await HostMembershipJoinController.refreshMutation.run(
      ref,
      (tx) => tx
          .get(hostMembershipJoinControllerProvider.notifier)
          .refresh(checkout.checkoutId),
    );
    if (mounted) setState(() => _checkout = next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = widget.plan;
    final terms = widget.terms;
    final prepaid = terms.isPrepaid;
    final providerName = hostMembershipProviderName(l10n, terms.provider);
    final subscriptionProviderName = hostSubscriptionProviderName(
      terms.provider,
      currency: terms.currency,
    );
    String intervalPrice(int paise, HostMembershipInterval interval) =>
        hostMembershipIntervalPrice(
          l10n,
          paise,
          interval,
          currency: terms.currency,
        );
    final start = ref.watch(HostMembershipJoinController.startMutation);
    final refresh = ref.watch(HostMembershipJoinController.refreshMutation);
    final checkout = _checkout;
    final price = plan.priceFor(_interval) ?? 0;
    final failed = start.hasError
        ? start
        : refresh.hasError
        ? refresh
        : null;

    return CatchSheet.standard(
      title: plan.name,
      subtitle: plan.description.isEmpty ? null : plan.description,
      glyph: CatchIcons.membership,
      footer: switch (checkout?.state) {
        HostMembershipCheckoutState.authorized => CatchButton.sheet(
          role: CatchButtonEmphasis.commit,
          label: l10n.membershipsJoinDone,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        HostMembershipCheckoutState.open => CatchButton.sheet(
          role: CatchButtonEmphasis.commit,
          label: prepaid
              ? l10n.membershipsRenewCheckStatus
              : l10n.membershipsJoinCheckStatus,
          status: refresh.isPending
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          onPressed: () => _refresh(checkout!),
        ),
        _ => CatchButton.sheet(
          role: CatchButtonEmphasis.commit,
          label: l10n.membershipsJoinAction(
            price: intervalPrice(price, _interval),
          ),
          status: start.isPending
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          onPressed: plan.isFull ? null : _start,
        ),
      },
      child: CatchStack(
        children: [
          if (failed != null)
            CatchLocalizedErrorBanner.mutation(
              mutation: failed,
              context: AppErrorContext.payments,
            ),
          if (checkout?.state == HostMembershipCheckoutState.authorized)
            CatchBanner(
              tone: CatchBannerTone.success,
              icon: CatchIcons.success,
              title: l10n.membershipsJoinWelcomeTitle(planName: plan.name),
              message: l10n.membershipsJoinWelcomeBody,
            )
          else if (checkout?.state == HostMembershipCheckoutState.open)
            CatchBanner(
              icon: CatchIcons.openExternal,
              title: prepaid
                  ? l10n.membershipsRenewPendingTitle(provider: providerName)
                  : l10n.membershipsJoinPendingTitle(
                      provider: subscriptionProviderName,
                    ),
              message: prepaid
                  ? l10n.membershipsJoinPendingBodyProvider(
                      provider: providerName,
                    )
                  : l10n.membershipsJoinPendingBody(
                      provider: subscriptionProviderName,
                    ),
              actions: [
                if (checkout!.authorizationUrl case final url?)
                  CatchButton(
                    label: prepaid
                        ? l10n.membershipsRenewReopen(provider: providerName)
                        : l10n.membershipsJoinReopen(
                            provider: subscriptionProviderName,
                          ),
                    size: CatchButtonSize.md,
                    variant: CatchButtonVariant.secondary,
                    onPressed: () => ref
                        .read(hostMembershipJoinControllerProvider.notifier)
                        .reopen(url),
                  ),
              ],
            )
          else if (checkout != null)
            CatchBanner(
              tone: CatchBannerTone.warning,
              icon: CatchIcons.warning,
              title: l10n.membershipsJoinExpiredTitle,
              message: l10n.membershipsJoinExpiredBody,
            ),
          CatchSection(
            children: [
              if (plan.intervals.length > 1)
                CatchField<HostMembershipInterval>.choices(
                  copy: catchFieldCopy(l10n),
                  title: l10n.membershipsJoinBillingTitle,
                  contract: CatchContractConstraints
                      .manageHostMembershipCheckoutCallablePayloadInterval,
                  contractValueBuilder: (interval) => interval.name,
                  values: plan.intervals,
                  itemLabelBuilder: (interval) =>
                      intervalPrice(plan.priceFor(interval)!, interval),
                  selected: {_interval},
                  onSelectionChanged: checkout == null
                      ? (selection) {
                          if (selection.isEmpty) return;
                          setState(() => _interval = selection.first);
                        }
                      : null,
                  icon: CatchIcons.payment,
                )
              else
                CatchField.read(
                  copy: catchFieldCopy(l10n),
                  title: l10n.membershipsJoinBillingTitle,
                  valueText: intervalPrice(price, _interval),
                  icon: CatchIcons.payment,
                ),
              for (final benefit in plan.benefits)
                CatchField.read(
                  copy: catchFieldCopy(l10n),
                  title: hostMembershipBenefitLabel(l10n, benefit),
                  icon: CatchIcons.check,
                ),
              for (final perk in plan.perks)
                CatchField.read(
                  copy: catchFieldCopy(l10n),
                  title: perk,
                  icon: CatchIcons.spark,
                ),
              if (plan.trialDays > 0)
                CatchField.read(
                  copy: catchFieldCopy(l10n),
                  title: l10n.membershipsJoinTrial(days: plan.trialDays),
                  icon: CatchIcons.time,
                ),
              if (plan.isFull)
                CatchField.read(
                  copy: catchFieldCopy(l10n),
                  title: l10n.membershipsPlanFull,
                  icon: CatchIcons.warning,
                ),
            ],
          ),
          CatchText(
            prepaid
                ? l10n.membershipsJoinPrepaidNote
                : l10n.membershipsJoinMandateNote(
                    provider: subscriptionProviderName,
                  ),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
    );
  }
}
