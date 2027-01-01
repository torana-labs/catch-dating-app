import 'dart:async';

import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens [plan] to edit, or a new plan without one.
Future<void> openHostMembershipPlan(
  BuildContext context, {
  required String organizerId,
  required String currencyCode,
  HostMembershipPlan? plan,
}) => Navigator.of(context).push<void>(
  // page-route: in-place -- takes the plan the list already read.
  MaterialPageRoute<void>(
    builder: (_) => HostMembershipPlanScreen(
      organizerId: organizerId,
      currencyCode: currencyCode,
      plan: plan,
    ),
  ),
);

enum _PlanField {
  name,
  description,
  monthly,
  annual,
  discount,
  memberCap,
  bookingCap,
  trialDays,
}

final _planLimits = <Object, CatchFieldLimits>{
  _PlanField.name: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanName
      .limits,
  _PlanField.description: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanDescription
      .limits
      .whenGiven,
  _PlanField.monthly: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanPricesMonthlyAmountPaise
      .limits,
  _PlanField.annual: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanPricesAnnualAmountPaise
      .limits,
  _PlanField.discount: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanBenefitsItemsPercentOff
      .limits
      .whenGiven,
  _PlanField.memberCap: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanMemberCap
      .limits,
  _PlanField.bookingCap: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanLimitsMaxUpcomingMemberPricedBookings
      .limits,
  _PlanField.trialDays: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanTrialDays
      .limits,
};

/// Creates or edits one membership plan: prices, cap, trial, enforced
/// benefits, free-text perks and the no-show booking cap.
class HostMembershipPlanScreen extends ConsumerStatefulWidget {
  const HostMembershipPlanScreen({
    super.key,
    required this.organizerId,
    required this.currencyCode,
    this.plan,
  });

  final String organizerId;

  /// The organizer's market currency (ISO 4217); its symbol prefixes every
  /// price field.
  final String currencyCode;
  final HostMembershipPlan? plan;

  @override
  ConsumerState<HostMembershipPlanScreen> createState() =>
      _HostMembershipPlanScreenState();
}

class _HostMembershipPlanScreenState
    extends ConsumerState<HostMembershipPlanScreen>
    with FormDraftKeeping {
  late String _name = widget.plan?.name ?? '';
  late String _description = widget.plan?.description ?? '';
  late String _perks = widget.plan?.perks.join('\n') ?? '';

  /// Every number of the plan, prices in minor units.
  late final Map<_PlanField, int?> _numbers = {
    _PlanField.monthly: widget.plan?.monthlyPriceInPaise,
    _PlanField.annual: widget.plan?.annualPriceInPaise,
    _PlanField.discount: widget.plan?.eventDiscount?.percentOff,
    _PlanField.memberCap: widget.plan?.memberCap,
    _PlanField.bookingCap: widget.plan?.maxUpcomingMemberPricedBookings,
    _PlanField.trialDays: widget.plan?.trialDays ?? 0,
  };
  late bool _earlyAccess = widget.plan?.hasEarlyAccess ?? false;
  late bool _membersOnly = widget.plan?.hasMembersOnlyAccess ?? false;

  /// What a ticket usually costs, only to judge the price by; never saved.
  int? _typicalTicket;
  bool _didReset = false;
  late final Map<String, Object?> _saved;

  Map<String, Object?> get _values => {
    'name': _name,
    'description': _description,
    'perks': _perks,
    for (final MapEntry(:key, :value) in _numbers.entries) key.name: value,
    'earlyAccess': _earlyAccess,
    'membersOnly': _membersOnly,
  };

  @override
  void initState() {
    super.initState();
    _saved = _values;
  }

  @override
  Map<String, Object?>? get draftValues => draftChanges(_saved, _values);

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(() {
      if (values['name'] case final String text) _name = text;
      if (values['description'] case final String text) _description = text;
      if (values['perks'] case final String text) _perks = text;
      for (final field in _numbers.keys) {
        if (!values.containsKey(field.name)) continue;
        // A draft kept before prices were numbers holds their text; its
        // numbers are left out.
        if (values[field.name] case final int? number) {
          _numbers[field] = number;
        }
      }
      if (values['earlyAccess'] case final bool on) _earlyAccess = on;
      if (values['membersOnly'] case final bool on) _membersOnly = on;
    });
    showCatchNotice(context, context.l10n.hostDraftBack);
  }

  void _edit(VoidCallback change) {
    setState(change);
    keepDraft();
  }

  void _number(_PlanField field, num? value) =>
      _edit(() => _numbers[field] = value?.toInt());

  /// Whether what is typed is outside what the server takes.
  bool _outOfRange(_PlanField field) {
    final value = _numbers[field];
    final limits = _planLimits[field]!;
    return value != null &&
        (value < (limits.min ?? value) || value > (limits.max ?? value));
  }

  static final _perkLength = CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanPerksItems
      .maxLength!;

  bool get _perkTooLong =>
      _perks.split('\n').any((perk) => perk.trim().length > _perkLength);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didReset) return;
    _didReset = true;
    HostMembershipsController.planMutation.reset(ref);
  }

  HostMembershipPlanDraft get _draft {
    final discount = _numbers[_PlanField.discount];
    return HostMembershipPlanDraft(
      name: _name,
      description: _description,
      monthlyPriceInPaise: _numbers[_PlanField.monthly],
      annualPriceInPaise: _numbers[_PlanField.annual],
      memberCap: _numbers[_PlanField.memberCap],
      trialDays: _numbers[_PlanField.trialDays] ?? 0,
      benefits: [
        if (discount != null && discount > 0)
          HostMembershipEventDiscount(discount),
        if (_earlyAccess) const HostMembershipEarlyAccess(),
        if (_membersOnly) const HostMembershipMembersOnlyAccess(),
      ],
      perks: _perks.split('\n'),
      maxUpcomingMemberPricedBookings: _numbers[_PlanField.bookingCap],
      sortOrder: widget.plan?.sortOrder ?? 0,
    );
  }

  /// Closes once the command is done; a refusal says why and keeps the form.
  Future<void> _run(
    Future<void> Function(HostMembershipsController) action, {
    Future<void> Function()? then,
  }) async {
    if (ref.read(HostMembershipsController.planMutation).isPending) return;
    try {
      await HostMembershipsController.planMutation.run(
        ref,
        (tx) => action(
          tx.get(
            hostMembershipsControllerProvider(widget.organizerId).notifier,
          ),
        ),
      );
      await then?.call();
    } on Object {
      // The banner says why.
    }
  }

  /// Asks first: nobody new can join from then on.
  Future<void> _archive(String planId) async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: l10n.hostMembershipsArchivePlanTitle,
      message: l10n.hostMembershipsArchivePlanBody,
      confirmLabel: l10n.hostMembershipsArchivePlan,
      cancelLabel: l10n.hostOrganizerCancel,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    await _run((c) => c.archivePlan(planId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = widget.plan;
    watchDraft('membership-plan/${widget.organizerId}/${plan?.id ?? 'new'}');
    final currency = fieldCurrency(widget.currencyCode);
    final mutation = ref.watch(HostMembershipsController.planMutation);
    final draft = _draft;
    final hint = hostMembershipPricingHint(
      monthlyPriceInPaise: draft.monthlyPriceInPaise,
      annualPriceInPaise: draft.annualPriceInPaise,
      typicalEventPriceInPaise: _typicalTicket,
      discountPercent: draft.benefits
          .whereType<HostMembershipEventDiscount>()
          .firstOrNull
          ?.percentOff,
    );
    String money(num? minor) =>
        formatMinorCurrency(minor!.toInt(), currencyCode: widget.currencyCode);
    String? range(_PlanField field, {String Function(num?)? shown}) {
      if (!_outOfRange(field)) return null;
      final limits = _planLimits[field]!;
      final text = shown ?? (value) => '$value';
      return l10n.hostFormPaymentAmountRange(
        min: text(limits.min),
        max: text(limits.max),
      );
    }

    final canSave =
        draft.isValid && !_perkTooLong && !_numbers.keys.any(_outOfRange);
    ref.listen(HostMembershipsController.planMutation, (previous, next) {
      if ((previous?.isPending ?? false) && next.isSuccess) {
        hostWorkspaceDone(context);
      }
    });
    // Leaving while the plan is on its way would hide whether it was saved.
    return PopScope(
      canPop: !mutation.isPending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-membership-plan-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            back: CatchTopBarBack(label: l10n.hostOrganizerBack),
            title: plan == null
                ? l10n.hostMembershipsNewPlan
                : l10n.hostMembershipsEditPlan,
          ),
          dock: CatchDock(
            primary: CatchDockAction(
              key: const ValueKey<String>('host-membership-plan-save'),
              label: l10n.hostMembershipsSavePlan,
              loading: mutation.isPending,
              onPressed: canSave
                  ? () => unawaited(
                      _run(
                        (c) => c.savePlan(draft: draft, existing: plan),
                        then: dropDraft,
                      ),
                    )
                  : null,
            ),
          ),
          body: CatchFormScope(
            limits: _planLimits,
            child: CatchPageBody.sections([
              if (mutation.hasError)
                CatchLocalizedErrorBanner.mutation(
                  mutation: mutation,
                  context: AppErrorContext.payments,
                ),
              CatchSection(
                children: [
                  CatchTextField(
                    key: const ValueKey('host-membership-plan-name'),
                    field: _PlanField.name,
                    label: l10n.hostMembershipsPlanName,
                    example: l10n.hostMembershipsPlanNameHint,
                    mode: CatchTextFieldMode.name,
                    value: _name,
                    onChanged: (value) => _edit(() => _name = value),
                  ),
                  CatchTextField.paragraph(
                    field: _PlanField.description,
                    label: l10n.hostMembershipsPlanDescription,
                    optional: true,
                    value: _description,
                    onChanged: (value) => _edit(() => _description = value),
                  ),
                  CatchMoneyField(
                    key: const ValueKey('host-membership-plan-monthly'),
                    field: _PlanField.monthly,
                    label: l10n.hostMembershipsMonthlyPrice,
                    currency: currency,
                    help: l10n.hostMembershipsPriceHelper,
                    error: range(_PlanField.monthly, shown: money),
                    amount: _numbers[_PlanField.monthly],
                    onChanged: (value) => _number(_PlanField.monthly, value),
                  ),
                  CatchMoneyField(
                    key: const ValueKey('host-membership-plan-annual'),
                    field: _PlanField.annual,
                    label: l10n.hostMembershipsAnnualPrice,
                    currency: currency,
                    error: range(_PlanField.annual, shown: money),
                    amount: _numbers[_PlanField.annual],
                    onChanged: (value) => _number(_PlanField.annual, value),
                  ),
                ],
              ),
              CatchSection(
                title: l10n.hostMembershipsBenefitsTitle,
                children: [
                  CatchNumberField(
                    key: const ValueKey('host-membership-plan-discount'),
                    field: _PlanField.discount,
                    label: l10n.hostMembershipsDiscount,
                    optional: true,
                    unit: '%',
                    help: l10n.hostMembershipsDiscountHelper,
                    error: range(_PlanField.discount),
                    value: _numbers[_PlanField.discount],
                    onChanged: (value) => _number(_PlanField.discount, value),
                  ),
                  CatchTextField.paragraph(
                    // No contract: it limits one perk, and the box holds one a line.
                    label: l10n.hostMembershipsPerks,
                    optional: true,
                    help: l10n.hostMembershipsPerksHelper,
                    error: _perkTooLong
                        ? l10n.hostMembershipsPerkTooLong(count: _perkLength)
                        : null,
                    value: _perks,
                    onChanged: (value) => _edit(() => _perks = value),
                  ),
                ],
              ),
              CatchSection(
                children: [
                  CatchSettingRow(
                    title: l10n.membershipsBenefitEarlyAccess,
                    support: l10n.hostMembershipsEarlyAccessBody,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanBenefitsItemsType,
                    value: _earlyAccess,
                    onChanged: (value) => _edit(() => _earlyAccess = value),
                  ),
                  CatchSettingRow(
                    title: l10n.membershipsBenefitMembersOnly,
                    support: l10n.hostMembershipsMembersOnlyBody,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanBenefitsItemsType,
                    value: _membersOnly,
                    onChanged: (value) => _edit(() => _membersOnly = value),
                  ),
                ],
              ),
              CatchSection(
                title: l10n.hostMembershipsLimitsTitle,
                children: [
                  CatchNumberField(
                    field: _PlanField.memberCap,
                    label: l10n.hostMembershipsMemberCap,
                    help: l10n.hostMembershipsMemberCapHelper,
                    error: range(_PlanField.memberCap),
                    value: _numbers[_PlanField.memberCap],
                    onChanged: (value) => _number(_PlanField.memberCap, value),
                  ),
                  CatchNumberField(
                    field: _PlanField.bookingCap,
                    label: l10n.hostMembershipsBookingCap,
                    help: l10n.hostMembershipsBookingCapHelper,
                    error: range(_PlanField.bookingCap),
                    value: _numbers[_PlanField.bookingCap],
                    onChanged: (value) => _number(_PlanField.bookingCap, value),
                  ),
                  CatchNumberField(
                    field: _PlanField.trialDays,
                    label: l10n.hostMembershipsTrialDays,
                    error: range(_PlanField.trialDays),
                    value: _numbers[_PlanField.trialDays],
                    onChanged: (value) => _number(_PlanField.trialDays, value),
                  ),
                ],
              ),
              CatchSection(
                title: l10n.hostMembershipsPricingHintTitle,
                children: [
                  CatchMoneyField(
                    key: const ValueKey('host-membership-plan-typical-ticket'),
                    // No contract: only to judge the price by, never sent.
                    label: l10n.hostMembershipsTypicalTicket,
                    currency: currency,
                    amount: _typicalTicket,
                    onChanged: (value) =>
                        setState(() => _typicalTicket = value),
                  ),
                  if (hint != HostMembershipPricingHint.none)
                    CatchNotice.inline(
                      key: const ValueKey('host-membership-pricing-hint'),
                      title: hint == HostMembershipPricingHint.belowTypicalSpend
                          ? l10n.hostMembershipsPricingHintLow
                          : l10n.hostMembershipsPricingHintHealthy,
                      body: l10n.hostMembershipsPricingHintBody(
                        events: hostMembershipPricingHintEventsPerMonth,
                      ),
                      tone: hint == HostMembershipPricingHint.belowTypicalSpend
                          ? CatchNoticeTone.warning
                          : CatchNoticeTone.neutral,
                      icon: CatchIcons.tip,
                    ),
                ],
              ),
              if (plan != null &&
                  plan.status != HostMembershipPlanStatus.archived)
                CatchSection(
                  children: [
                    if (plan.status == HostMembershipPlanStatus.draft)
                      CatchTaskRow.action(
                        key: const ValueKey('host-membership-plan-publish'),
                        title: l10n.hostMembershipsPlanIsDraft,
                        support: l10n.hostMembershipsPublishPlanBody,
                        action: CatchRowEndAction(
                          label: l10n.hostMembershipsPublishPlan,
                          onPressed: () =>
                              unawaited(_run((c) => c.publishPlan(plan.id))),
                        ),
                      ),
                    CatchLinkRow(
                      key: const ValueKey('host-membership-plan-archive'),
                      title: l10n.hostMembershipsArchivePlan,
                      support: l10n.hostMembershipsArchivePlanBody,
                      destructive: true,
                      onTap: () => unawaited(_archive(plan.id)),
                    ),
                  ],
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
