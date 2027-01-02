import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_pages/memberships/host_membership_join_controller.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_checkout.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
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
      sample: [HostMembershipJoinSheet.sampleOf(organizerId, planId)],
      builder: (context, plans) {
        final plan = plans.where((plan) => plan.id == planId).firstOrNull;
        if (plan == null) {
          return CatchSheet.sections([
            CatchText(context.l10n.membershipsPlanUnavailableBody),
          ], title: context.l10n.membershipsPlanUnavailableTitle);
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

  /// The plan [planId] as it usually looks, for the outlines while it loads.
  static HostMembershipPlan sampleOf(String organizerId, String planId) =>
      HostMembershipPlan(
        id: planId,
        organizerId: organizerId,
        name: CatchSkeleton.sampleRecordTitle,
        description: CatchSkeleton.sampleDescriptionText,
        status: HostMembershipPlanStatus.published,
        monthlyPriceInPaise: 100000,
        annualPriceInPaise: 1000000,
        memberCap: null,
        activeMemberCount: 0,
        trialDays: 0,
        benefits: const [],
        perks: const [
          CatchSkeleton.sampleMetadataText,
          CatchSkeleton.sampleSupportingText,
        ],
        maxUpcomingMemberPricedBookings: 0,
        sortOrder: 0,
        revision: 0,
      );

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
    final reopen = ref.watch(HostMembershipJoinController.reopenMutation);
    final checkout = _checkout;
    final price = plan.priceFor(_interval) ?? 0;
    final failed = start.hasError
        ? start
        : refresh.hasError
        ? refresh
        : null;

    return CatchSheet.sections(
      [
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
                  onPressed: () => HostMembershipJoinController.reopenMutation
                      .run(
                        ref,
                        (tx) => tx
                            .get(hostMembershipJoinControllerProvider.notifier)
                            .reopen(url),
                      )
                      .ignore(),
                ),
            ],
          )
        else if (checkout != null)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            title: l10n.membershipsJoinExpiredTitle,
            body: l10n.membershipsJoinExpiredBody,
          ),
        if (plan.intervals.length > 1)
          CatchSection(
            title: l10n.membershipsJoinBillingTitle,
            children: [
              for (final interval in plan.intervals)
                CatchChoiceRow(
                  title: intervalPrice(plan.priceFor(interval)!, interval),
                  selected: _interval == interval,
                  onTap: checkout == null
                      ? () => setState(() => _interval = interval)
                      : null,
                ),
            ],
          )
        else
          CatchSection(
            children: [
              CatchFactRow(
                label: l10n.membershipsJoinBillingTitle,
                value: intervalPrice(price, _interval),
              ),
            ],
          ),
        // What the plan gives, apart from what it costs.
        CatchSection(
          children: [
            for (final gives in [
              for (final benefit in plan.benefits)
                hostMembershipBenefitLabel(l10n, benefit),
              ...plan.perks,
              if (plan.trialDays > 0)
                l10n.membershipsJoinTrial(days: plan.trialDays),
            ])
              CatchFactRow(label: gives, value: null),
          ],
        ),
        if (plan.isFull)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l10n.membershipsPlanFull,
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
      title: plan.name,
      subtitle: plan.description.isEmpty ? null : plan.description,
      error: reopen.hasError
          ? l10n.membershipsReopenFailed
          : failed == null
          ? null
          : mutationErrorMessage(
              failed,
              l10n: l10n,
              context: AppErrorContext.payments,
            ),
      primary: switch (checkout?.state) {
        HostMembershipCheckoutState.authorized => CatchDockAction(
          label: l10n.sharedActionDone,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        HostMembershipCheckoutState.open => CatchDockAction(
          label: prepaid
              ? l10n.membershipsRenewCheckStatus
              : l10n.membershipsJoinCheckStatus,
          loading: refresh.isPending,
          onPressed: () => _refresh(checkout!),
        ),
        _ => CatchDockAction(
          label: l10n.membershipsJoinAction(
            price: intervalPrice(price, _interval),
          ),
          loading: start.isPending,
          onPressed: plan.isFull ? null : _start,
        ),
      },
    );
  }
}
