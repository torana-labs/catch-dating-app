import 'dart:async';

import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the host fills in, by the name its kept draft has.
enum _PlanField {
  name,
  description,
  monthly,
  annual,
  discount,
  perks,
  memberCap,
  bookingCap,
  trialDays,
}

/// What each may hold, from the call that saves the plan. A plan needs its
/// name, and one price of the two.
final _planLimits = <_PlanField, CatchFieldLimits>{
  _PlanField.name: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanName
      .limits,
  _PlanField.description: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanDescription
      .limits
      .whenGiven,
  _PlanField.monthly: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanPricesMonthlyAmountPaise
      .limits
      .whenGiven,
  _PlanField.annual: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanPricesAnnualAmountPaise
      .limits
      .whenGiven,
  // 0 means no discount, as an empty box does.
  _PlanField.discount: CatchFieldLimits(
    min: 0,
    max: CatchContractConstraints
        .manageHostMembershipPlansCallablePayloadPlanBenefitsItemsPercentOff
        .maximum,
  ),
  // The box holds every perk, one per line, so one perk's length says nothing
  // about it.
  _PlanField.perks: const CatchFieldLimits(),
  _PlanField.memberCap: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanMemberCap
      .limits,
  _PlanField.bookingCap: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanLimitsMaxUpcomingMemberPricedBookings
      .limits,
  _PlanField.trialDays: CatchContractConstraints
      .manageHostMembershipPlansCallablePayloadPlanTrialDays
      .limits
      .whenGiven,
};

/// What one perk, a line of the box, may hold.
final _perkLimits = CatchContractConstraints
    .manageHostMembershipPlansCallablePayloadPlanPerksItems
    .limits;

/// How many perks the call that saves the plan takes.
final _mostPerks = CatchContractConstraints
    .manageHostMembershipPlansCallablePayloadPlanPerks
    .maxItems!;

/// Which of the page's three commands was pressed last.
enum _PlanCommand { save, publish, archive }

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
  late final Map<_PlanField, String> _texts = {
    _PlanField.name: widget.plan?.name ?? '',
    _PlanField.description: widget.plan?.description ?? '',
    _PlanField.perks: widget.plan?.perks.join('\n') ?? '',
  };

  /// Prices count the currency's smallest coin.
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

  /// Only for the hint under it; never saved.
  int? _typicalTicket;
  bool _didReset = false;
  _PlanCommand _pressed = _PlanCommand.save;

  /// The plan as the server last had it. "Put on sale" saves first, so it can
  /// be newer than the one this page opened with.
  late HostMembershipPlan? _plan = widget.plan;
  late Map<String, Object?> _saved;

  Map<String, Object?> get _values => {
    for (final MapEntry(:key, :value) in _texts.entries) key.name: value,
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
      for (final field in _texts.keys.toList()) {
        if (values[field.name] case final String text) _texts[field] = text;
      }
      for (final field in _numbers.keys.toList()) {
        if (!values.containsKey(field.name)) continue;
        final price = field == _PlanField.monthly || field == _PlanField.annual;
        final number = switch (values[field.name]) {
          final int number => number,
          // Drafts from before this version kept what was typed, prices in
          // whole units.
          final String typed => switch (int.tryParse(typed.trim())) {
            final whole? when price => whole * 100,
            final whole => whole,
          },
          _ => null,
        };
        // A box only says what is wrong once it was left, so a number the
        // plan may not have would keep Save off without a reason.
        if (_fits(field, number)) _numbers[field] = number;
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
      name: _texts[_PlanField.name]!,
      description: _texts[_PlanField.description]!,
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
      perks: _texts[_PlanField.perks]!.split('\n'),
      maxUpcomingMemberPricedBookings: _numbers[_PlanField.bookingCap],
      sortOrder: _plan?.sortOrder ?? 0,
    );
  }

  /// Whether [field] may hold [number].
  bool _fits(_PlanField field, int? number) {
    final CatchFieldLimits(:min, :max) = _planLimits[field]!;
    return number == null ||
        (min == null || number >= min) && (max == null || number <= max);
  }

  /// Says which perk is too long or that there are too many; null when all of
  /// them can be saved.
  String? _perksError(AppLocalizations l10n) {
    final perks = [
      for (final line in _texts[_PlanField.perks]!.split('\n'))
        if (line.trim() case final perk when perk.isNotEmpty) perk,
    ];
    for (final perk in perks) {
      if (perk.length <= _perkLimits.maxLength!) continue;
      return l10n.hostMembershipsPerkTooLong(count: _perkLimits.maxLength!);
    }
    return perks.length > _mostPerks
        ? l10n.hostMembershipsTooManyPerks(count: _mostPerks)
        : null;
  }

  /// Closes once the command is done; a refusal says why and keeps the form.
  /// One at a time: a press during another does nothing, since the page closes
  /// with the first.
  Future<void> _run(
    _PlanCommand command,
    Future<void> Function(HostMembershipsController) action, {
    Future<void> Function()? then,
  }) async {
    if (ref.read(HostMembershipsController.planMutation).isPending) return;
    setState(() => _pressed = command);
    try {
      // provider-graph: ownership-widget-async-callback:_HostMembershipPlanScreenState._run:await:action watch CAT156 -- Each action is a HostMembershipsController command inside planMutation, which owns pending and failure. The page only keeps which button was pressed, so the right one shows it.
      await HostMembershipsController.planMutation.run(
        ref,
        (tx) => action(
          tx.get(
            hostMembershipsControllerProvider(widget.organizerId).notifier,
          ),
        ),
      );
      // provider-graph: ownership-widget-async-callback:_HostMembershipPlanScreenState._run:await:then watch CAT156 -- Drops what this phone kept of the form once the server has it. It stays outside the mutation, so a failing phone store never reads as a failed save.
      await then?.call();
    } on Object {
      // The banner says why.
    }
  }

  /// Asks first: nobody new can join from then on. A draft never had anybody,
  /// and leaves the host's list as if it were deleted.
  Future<void> _archive(HostMembershipPlan plan) async {
    if (ref.read(HostMembershipsController.planMutation).isPending) return;
    final l10n = context.l10n;
    final draft = plan.status == HostMembershipPlanStatus.draft;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: draft
          ? l10n.hostMembershipsDeleteDraftTitle
          : l10n.hostMembershipsArchivePlanTitle,
      message: draft
          ? l10n.hostMembershipsDeleteDraftBody
          : l10n.hostMembershipsArchivePlanBody,
      confirmLabel: draft
          ? l10n.hostMembershipsDeleteDraft
          : l10n.hostMembershipsArchivePlan,
      cancelLabel: l10n.hostOrganizerCancel,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    await _run(
      _PlanCommand.archive,
      (c) => c.archivePlan(plan.id),
      then: dropDraft,
    );
  }

  Future<void> _putOnSale(
    HostMembershipsController controller,
    HostMembershipPlan plan,
    HostMembershipPlanDraft draft,
  ) async {
    final values = _values;
    if (draftValues != null) {
      final saved = await controller.savePlan(draft: draft, existing: plan);
      // Should the sale fail, the next try starts from what was just saved.
      if (mounted) {
        setState(() {
          _plan = saved ?? plan;
          _saved = values;
        });
        keepDraft();
      }
    }
    await controller.publishPlan(plan.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = _plan;
    watchDraft('membership-plan/${widget.organizerId}/${plan?.id ?? 'new'}');
    final currency = fieldCurrency(widget.currencyCode);
    final mutation = ref.watch(HostMembershipsController.planMutation);
    bool busy(_PlanCommand command) =>
        mutation.isPending && _pressed == command;
    final saving = _pressed == _PlanCommand.save;
    final onlyDraft = plan?.status == HostMembershipPlanStatus.draft;
    final failed = mutation.hasError
        ? CatchLocalizedErrorBanner.mutation(
            mutation: mutation,
            context: AppErrorContext.payments,
          )
        : null;
    final draft = _draft;
    final perksError = _perksError(l10n);
    final fits =
        draft.isValid &&
        perksError == null &&
        _numbers.entries.every((entry) => _fits(entry.key, entry.value));
    final hint = hostMembershipPricingHint(
      monthlyPriceInPaise: draft.monthlyPriceInPaise,
      annualPriceInPaise: draft.annualPriceInPaise,
      typicalEventPriceInPaise: _typicalTicket,
      discountPercent: draft.benefits
          .whereType<HostMembershipEventDiscount>()
          .firstOrNull
          ?.percentOff,
    );
    void number(_PlanField field, num? value) =>
        _edit(() => _numbers[field] = value?.toInt());
    void text(_PlanField field, String value) =>
        _edit(() => _texts[field] = value);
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
            header: saving ? failed : null,
            primary: CatchDockAction(
              key: const ValueKey<String>('host-membership-plan-save'),
              label: l10n.hostMembershipsSavePlan,
              loading: busy(_PlanCommand.save),
              onPressed: fits
                  ? () => unawaited(
                      _run(
                        _PlanCommand.save,
                        (c) => c.savePlan(draft: draft, existing: plan),
                        then: dropDraft,
                      ),
                    )
                  : null,
            ),
          ),
          body: CatchFormScope(
            limits: _planLimits,
            child: CatchPageBody.screen(
              lane: CatchPageBodySize.reading,
              children: [
                CatchSection(
                  children: [
                    CatchTextField(
                      key: const ValueKey('host-membership-plan-name'),
                      field: _PlanField.name,
                      label: l10n.hostMembershipsPlanName,
                      example: l10n.hostMembershipsPlanNameHint,
                      mode: CatchTextFieldMode.name,
                      value: _texts[_PlanField.name]!,
                      onChanged: (value) => text(_PlanField.name, value),
                    ),
                    CatchTextField.paragraph(
                      field: _PlanField.description,
                      label: l10n.hostMembershipsPlanDescription,
                      optional: true,
                      value: _texts[_PlanField.description]!,
                      onChanged: (value) => text(_PlanField.description, value),
                    ),
                    // One of the two is needed, so neither says "Optional".
                    CatchMoneyField(
                      key: const ValueKey('host-membership-plan-monthly'),
                      field: _PlanField.monthly,
                      label: l10n.hostMembershipsMonthlyPrice,
                      currency: currency,
                      amount: _numbers[_PlanField.monthly],
                      onChanged: (value) => number(_PlanField.monthly, value),
                      // The limits it names are in rupees.
                      help: widget.currencyCode == 'INR'
                          ? l10n.hostMembershipsPriceHelper
                          : null,
                    ),
                    CatchMoneyField(
                      key: const ValueKey('host-membership-plan-annual'),
                      field: _PlanField.annual,
                      label: l10n.hostMembershipsAnnualPrice,
                      currency: currency,
                      amount: _numbers[_PlanField.annual],
                      onChanged: (value) => number(_PlanField.annual, value),
                    ),
                  ],
                ),
                CatchSection(
                  title: l10n.hostMembershipsBenefitsTitle,
                  children: [
                    CatchNumberField(
                      key: const ValueKey('host-membership-plan-discount'),
                      // No contract: 0 is no discount here, which its limits leave out.
                      field: _PlanField.discount,
                      label: l10n.hostMembershipsDiscount,
                      optional: true,
                      unit: '%',
                      value: _numbers[_PlanField.discount],
                      onChanged: (value) => number(_PlanField.discount, value),
                      help: l10n.hostMembershipsDiscountHelper,
                    ),
                    CatchTextField.paragraph(
                      key: const ValueKey('host-membership-plan-perks'),
                      // No contract: each line is a perk, and _perksError checks them.
                      field: _PlanField.perks,
                      label: l10n.hostMembershipsPerks,
                      optional: true,
                      value: _texts[_PlanField.perks]!,
                      onChanged: (value) => text(_PlanField.perks, value),
                      help: l10n.hostMembershipsPerksHelper,
                      error: perksError,
                    ),
                  ],
                ),
                CatchSection(
                  children: [
                    CatchSettingRow(
                      title: l10n.membershipsBenefitEarlyAccess,
                      support: l10n.hostMembershipsEarlyAccessBody,
                      value: _earlyAccess,
                      onChanged: (value) => _edit(() => _earlyAccess = value),
                    ),
                    CatchSettingRow(
                      title: l10n.membershipsBenefitMembersOnly,
                      support: l10n.hostMembershipsMembersOnlyBody,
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
                      optional: true,
                      value: _numbers[_PlanField.memberCap],
                      onChanged: (value) => number(_PlanField.memberCap, value),
                      help: l10n.hostMembershipsMemberCapHelper,
                    ),
                    CatchNumberField(
                      field: _PlanField.bookingCap,
                      label: l10n.hostMembershipsBookingCap,
                      optional: true,
                      value: _numbers[_PlanField.bookingCap],
                      onChanged: (value) =>
                          number(_PlanField.bookingCap, value),
                      help: l10n.hostMembershipsBookingCapHelper,
                    ),
                    CatchNumberField(
                      key: const ValueKey('host-membership-plan-trial'),
                      field: _PlanField.trialDays,
                      label: l10n.hostMembershipsTrialDays,
                      optional: true,
                      unit: l10n.hostMembershipsTrialDaysUnit,
                      value: _numbers[_PlanField.trialDays],
                      onChanged: (value) => number(_PlanField.trialDays, value),
                    ),
                  ],
                ),
                CatchSection(
                  title: l10n.hostMembershipsPricingHintTitle,
                  children: [
                    CatchMoneyField(
                      key: const ValueKey(
                        'host-membership-plan-typical-ticket',
                      ),
                      // No contract: only for the hint below; never saved.
                      label: l10n.hostMembershipsTypicalTicket,
                      currency: currency,
                      optional: true,
                      amount: _typicalTicket,
                      onChanged: (value) =>
                          setState(() => _typicalTicket = value),
                    ),
                    if (hint != HostMembershipPricingHint.none)
                      CatchNotice.inline(
                        key: const ValueKey('host-membership-pricing-hint'),
                        title:
                            hint == HostMembershipPricingHint.belowTypicalSpend
                            ? l10n.hostMembershipsPricingHintLow
                            : l10n.hostMembershipsPricingHintHealthy,
                        body: l10n.hostMembershipsPricingHintBody(
                          events: hostMembershipPricingHintEventsPerMonth,
                        ),
                        tone:
                            hint == HostMembershipPricingHint.belowTypicalSpend
                            ? CatchNoticeTone.warning
                            : CatchNoticeTone.neutral,
                        icon: CatchIcons.tip,
                      ),
                  ],
                ),
                if (!saving) ?failed,
                if (plan != null &&
                    plan.status != HostMembershipPlanStatus.archived)
                  CatchSection(
                    children: [
                      if (onlyDraft)
                        CatchTaskRow.action(
                          key: const ValueKey('host-membership-plan-publish'),
                          title: l10n.hostMembershipsPlanIsDraft,
                          support: l10n.hostMembershipsPublishPlanBody,
                          action: CatchRowEndAction(
                            label: l10n.hostMembershipsPublishPlan,
                            busy: busy(_PlanCommand.publish),
                            // What goes on sale is what the page shows, so
                            // changes are saved first.
                            onPressed: fits
                                ? () => unawaited(
                                    _run(
                                      _PlanCommand.publish,
                                      (c) => _putOnSale(c, plan, draft),
                                      then: dropDraft,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      CatchLinkRow(
                        key: const ValueKey('host-membership-plan-archive'),
                        title: onlyDraft
                            ? l10n.hostMembershipsDeleteDraft
                            : l10n.hostMembershipsArchivePlan,
                        support: onlyDraft
                            ? l10n.hostMembershipsDeleteDraftBody
                            : l10n.hostMembershipsArchivePlanBody,
                        destructive: true,
                        busy: busy(_PlanCommand.archive),
                        onTap: () => unawaited(_archive(plan)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
