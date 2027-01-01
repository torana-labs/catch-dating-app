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
            CatchNotice.inline(
              tone: CatchNoticeTone.success,
              title: l10n.membershipsJoinWelcomeTitle(planName: plan.name),
              body: l10n.membershipsJoinWelcomeBody,
            )
          else if (checkout?.state == HostMembershipCheckoutState.open)
            CatchNotice.inline(
              icon: CatchIcons.openExternal,
              title: prepaid
                  ? l10n.membershipsRenewPendingTitle(provider: providerName)
                  : l10n.membershipsJoinPendingTitle(
                      provider: subscriptionProviderName,
                    ),
              body: prepaid
                  ? l10n.membershipsJoinPendingBodyProvider(
                      provider: providerName,
                    )
                  : l10n.membershipsJoinPendingBody(
                      provider: subscriptionProviderName,
                    ),
              actions: [
                if (checkout!.authorizationUrl case final url?)
                  CatchNoticeAction(
                    label: prepaid
                        ? l10n.membershipsRenewReopen(provider: providerName)
                        : l10n.membershipsJoinReopen(
                            provider: subscriptionProviderName,
                          ),
                    onPressed: () => ref
                        .read(hostMembershipJoinControllerProvider.notifier)
                        .reopen(url),
                  ),
              ],
            )
          else if (checkout != null)
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              title: l10n.membershipsJoinExpiredTitle,
              body: l10n.membershipsJoinExpiredBody,
            ),
          CatchSection(
            children: [
              if (plan.intervals.length > 1)
                CatchControlField(
                  label: l10n.membershipsJoinBillingTitle,
                  child: CatchStack(
                    gap: CatchStackGap.g8,
                    children: [
                      for (final interval in plan.intervals)
                        CatchChoiceTile(
                          variant: CatchChoiceTileVariant.row,
                          title: intervalPrice(
                            plan.priceFor(interval)!,
                            interval,
                          ),
                          contract: CatchContractConstraints
                              .manageHostMembershipCheckoutCallablePayloadInterval,
                          contractValue: interval.name,
                          selected: _interval == interval,
                          onTap: checkout == null
                              ? () => setState(() => _interval = interval)
                              : null,
                        ),
                    ],
                  ),
                )
              else
                CatchFactRow(
                  label: l10n.membershipsJoinBillingTitle,
                  value: intervalPrice(price, _interval),
                ),
            ],
          ),
          // What the plan gives, apart from what it costs.
          CatchSection(
            children: [
              for (final benefit in plan.benefits)
                CatchIndexRow(
                  title: hostMembershipBenefitLabel(l10n, benefit),
                  icon: CatchIcons.check,
                  titleMaxLines: 3,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              for (final perk in plan.perks)
                CatchIndexRow(
                  title: perk,
                  icon: CatchIcons.spark,
                  titleMaxLines: 3,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              if (plan.trialDays > 0)
                CatchIndexRow(
                  title: l10n.membershipsJoinTrial(days: plan.trialDays),
                  icon: CatchIcons.time,
                  titleMaxLines: 3,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              if (plan.isFull)
                CatchIndexRow(
                  title: l10n.membershipsPlanFull,
                  icon: CatchIcons.warning,
                  titleMaxLines: 3,
                  onTap: null,
                  end: const CatchRowEnd.none(),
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
