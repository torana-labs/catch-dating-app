import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_host_app/create/host_event_membership_rules_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long before everyone else members can book, in minutes.
final _earlyAccess = [
  for (final hours in [1, 2, 6, 12, 24, 48, 72, 168])
    if (hours <=
        CatchContractConstraints
            .manageEventMembershipRulesCallablePayloadEarlyAccessHours
            .maximum!)
      hours * Duration.minutesPerHour,
];

/// Event editor rules for paid members: per-plan member price (100% off is
/// included), an early-access window and a members-only flag. Saved on its
/// own so it never changes the event's booking policy.
class HostedEventMembershipRulesSection extends ConsumerWidget {
  const HostedEventMembershipRulesSection({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = hostEventMembershipRulesControllerProvider(eventId);
    void retryRules() => ref.invalidate(provider);
    return CatchAsyncBoundary<HostEventMembershipRules>(
      value: ref.watch(provider),
      onRetry: retryRules,
      loadingBuilder: (_) => CatchSection(
        title: l10n.hostMembershipsEventRulesTitle,
        more: CatchSectionMore(
          label: l10n.hostEventsStillLoading,
          status: CatchButtonStatus.loading,
          onPressed: () {},
        ),
        children: const [],
      ),
      errorBuilder: (_, error, _, _) => CatchSection(
        title: l10n.hostMembershipsEventRulesTitle,
        more: CatchSectionMore(
          label: l10n.hostEventsRetry,
          error: appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.event,
          ),
          onPressed: retryRules,
        ),
        children: const [],
      ),
      builder: (context, rules) => rules.hasPlans
          ? HostedEventMembershipRulesEditor(
              key: ValueKey('membership-rules-${rules.revision}'),
              rules: rules,
            )
          : const SizedBox.shrink(),
    );
  }
}

class HostedEventMembershipRulesEditor extends ConsumerStatefulWidget {
  const HostedEventMembershipRulesEditor({super.key, required this.rules});

  final HostEventMembershipRules rules;

  @override
  ConsumerState<HostedEventMembershipRulesEditor> createState() =>
      _HostedEventMembershipRulesEditorState();
}

class _HostedEventMembershipRulesEditorState
    extends ConsumerState<HostedEventMembershipRulesEditor> {
  late final Map<String, int?> _percentOff = {
    for (final plan in widget.rules.plans)
      plan.planId: switch (widget.rules.overrideFor(plan.planId)) {
        HostEventMemberPriceOverride(:final percentOff?) => percentOff,
        HostEventMemberPriceOverride(priceInPaise: 0) => 100,
        _ => null,
      },
  };
  late int? _earlyAccessHours = widget.rules.earlyAccessHours;
  late bool _membersOnly = widget.rules.membersOnly;

  List<HostEventMemberPriceOverride> get _overrides => [
    for (final MapEntry(key: planId, value: percent) in _percentOff.entries)
      if (percent != null && percent > 0)
        HostEventMemberPriceOverride.percentOff(
          planId: planId,
          percentOff: percent.clamp(1, 100),
        ),
  ];

  bool get _givesEarlyAccess =>
      widget.rules.plans.any((plan) => plan.grantsEarlyAccess);
  bool get _givesMembersOnly =>
      widget.rules.plans.any((plan) => plan.grantsMembersOnlyAccess);

  void _save() => HostEventMembershipRulesController.saveMutation
      .run(
        ref,
        (tx) => tx
            .get(
              hostEventMembershipRulesControllerProvider(
                widget.rules.eventId,
              ).notifier,
            )
            .save(
              overrides: _overrides,
              // Saving either is refused while no plan gives it.
              earlyAccessHours: _givesEarlyAccess ? _earlyAccessHours : null,
              membersOnly: _givesMembersOnly && _membersOnly,
            ),
      )
      .ignore();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rules = widget.rules;
    final saving = ref.watch(HostEventMembershipRulesController.saveMutation);
    final opensAt = rules.generalSaleOpensAt;
    return CatchFormScope(
      // Nothing here has to be filled in, so no field says that it is optional.
      limits: {
        CreateField.memberDiscount:
            createFieldLimits[CreateField.memberDiscount]!,
      },
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchSection(
            key: const ValueKey('hosted-event-membership-rules'),
            title: l10n.hostMembershipsEventRulesTitle,
            dividers: CatchSectionPlacement.none,
            children: [
              for (final plan in rules.plans)
                CatchNumberField(
                  key: ValueKey('membership-rules-percent-${plan.planId}'),
                  field: CreateField.memberDiscount,
                  label: l10n.hostMembershipsEventRulesPlanDiscount(
                    planName: plan.name,
                  ),
                  // An empty box means the plan's own discount.
                  help: _percentOff[plan.planId] == null
                      ? l10n.hostMembershipsEventRulesDiscountHint
                      : null,
                  unit: '%',
                  optional: true,
                  value: _percentOff[plan.planId],
                  onChanged: (percent) => setState(
                    () => _percentOff[plan.planId] = percent?.toInt(),
                  ),
                ),
              CatchDurationField(
                key: const ValueKey('membership-rules-early-access'),
                label: l10n.hostMembershipsEventRulesEarlyAccess,
                help: !_givesEarlyAccess
                    ? l10n.hostMembershipsEventRulesEarlyAccessNoPlan
                    : opensAt == null
                    ? l10n.hostMembershipsEventRulesEarlyAccessHelper
                    : l10n.hostMembershipsEventRulesGeneralSale(
                        date: EventFormatters.shortDate(opensAt),
                        time: EventFormatters.time(opensAt),
                      ),
                optional: true,
                minutes: switch (_earlyAccessHours) {
                  null => null,
                  final hours => hours * Duration.minutesPerHour,
                },
                steps: _earlyAccess,
                onChanged: _givesEarlyAccess
                    ? (minutes) => setState(
                        () => _earlyAccessHours = minutes == null
                            ? null
                            : minutes ~/ Duration.minutesPerHour,
                      )
                    : null,
              ),
            ],
          ),
          CatchSection(
            children: [
              CatchSettingRow(
                key: const ValueKey('membership-rules-members-only'),
                title: l10n.hostMembershipsEventRulesMembersOnly,
                support: _givesMembersOnly
                    ? l10n.hostMembershipsEventRulesMembersOnlyBody
                    : l10n.hostMembershipsEventRulesMembersOnlyNoPlan,
                value: _givesMembersOnly && _membersOnly,
                onChanged: _givesMembersOnly
                    ? (value) => setState(() => _membersOnly = value)
                    : null,
              ),
            ],
          ),
          CatchStack(
            children: [
              if (saving.hasError)
                CatchLocalizedErrorBanner.mutation(
                  mutation: saving,
                  context: AppErrorContext.event,
                ),
              CatchButton(
                key: const ValueKey('membership-rules-save'),
                label: l10n.hostMembershipsEventRulesSave,
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                status: saving.isPending
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: _save,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
