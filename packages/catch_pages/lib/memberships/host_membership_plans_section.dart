import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_pages/memberships/host_membership_plan_sheet.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer page's membership offer. Renders nothing until the
/// organizer has a published plan, so it never adds an empty section.
class HostMembershipPlansSection extends ConsumerWidget {
  const HostMembershipPlansSection({
    super.key,
    required this.organizerId,
    required this.currency,
  });

  final String organizerId;

  /// The organizer's market currency, which its plans' prices are in.
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = catchAsyncStateFromAsyncValue(
      ref.watch(watchPublishedHostMembershipPlansProvider(organizerId)),
    ).value;
    if (plans == null || plans.isEmpty) return const SizedBox.shrink();
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    final memberships = uid == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchMyHostMembershipsProvider(uid)),
          ).value;
    final current = memberships
        ?.where(
          (membership) =>
              membership.organizerId == organizerId && membership.isCurrent,
        )
        .firstOrNull;
    return HostMembershipPlansList(
      plans: plans,
      currentMembership: current,
      currency: currency,
      onOpenPlan: (plan) => showHostMembershipPlanSheet(
        context,
        organizerId: organizerId,
        planId: plan.id,
        currency: currency,
      ),
    );
  }
}

/// Provider-free plan rows, reused by previews and tests.
class HostMembershipPlansList extends StatelessWidget {
  const HostMembershipPlansList({
    super.key,
    required this.plans,
    required this.currentMembership,
    required this.currency,
    required this.onOpenPlan,
  });

  final List<HostMembershipPlan> plans;
  final HostMembership? currentMembership;

  /// The organizer's market currency: a plan's prices are in it unless the
  /// plan carries its own terms.
  final String currency;
  final ValueChanged<HostMembershipPlan> onOpenPlan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filled = CatchFilled.of(plans);
    if (filled == null) return const SizedBox.shrink();
    return CatchSection(
      title: l10n.membershipsPlansSectionTitle,
      children: [
        for (final plan in filled)
          CatchField.nav(
            copy: catchFieldCopy(l10n),
            key: ValueKey('host-membership-plan-${plan.id}'),
            title: plan.name,
            body: [
              for (final benefit in plan.benefits)
                hostMembershipBenefitLabel(l10n, benefit),
              ...plan.perks,
            ].join(' · '),
            valueText: currentMembership?.planId == plan.id
                ? l10n.membershipsPlanYourPlan
                : plan.isFull
                ? l10n.membershipsPlanFull
                : hostMembershipPlanPriceSummary(
                    l10n,
                    plan,
                    currency: plan.termsOr(currency).currency,
                  ),
            icon: CatchIcons.membership,
            // A current member cannot buy a second membership here.
            onTap: currentMembership == null && !plan.isFull
                ? () => onOpenPlan(plan)
                : null,
          ),
      ],
    );
  }
}
