import 'dart:async';

import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Whole currency units typed by the organizer, as minor units (cents,
/// paise, paisa).
int? _majorToMinor(String text) {
  final value = int.tryParse(text.trim());
  return value == null ? null : value * 100;
}

int? _optionalInt(String text) => int.tryParse(text.trim());

String _minorToMajor(int? minor) => minor == null ? '' : '${minor ~/ 100}';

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
  late final _name = TextEditingController(text: widget.plan?.name);
  late final _description = TextEditingController(
    text: widget.plan?.description,
  );
  late final _monthly = TextEditingController(
    text: _minorToMajor(widget.plan?.monthlyPriceInPaise),
  );
  late final _annual = TextEditingController(
    text: _minorToMajor(widget.plan?.annualPriceInPaise),
  );
  late final _memberCap = TextEditingController(
    text: widget.plan?.memberCap?.toString(),
  );
  late final _trialDays = TextEditingController(
    text: (widget.plan?.trialDays ?? 0).toString(),
  );
  late final _discount = TextEditingController(
    text: widget.plan?.eventDiscount?.percentOff.toString(),
  );
  late final _bookingCap = TextEditingController(
    text: widget.plan?.maxUpcomingMemberPricedBookings?.toString(),
  );
  late final _perks = TextEditingController(
    text: widget.plan?.perks.join('\n'),
  );
  final _typicalTicket = TextEditingController();
  bool _didReset = false;
  late bool _earlyAccess = widget.plan?.hasEarlyAccess ?? false;
  late bool _membersOnly = widget.plan?.hasMembersOnlyAccess ?? false;

  /// Every text of the plan, by the name its draft has.
  late final _texts = {
    'name': _name,
    'description': _description,
    'monthly': _monthly,
    'annual': _annual,
    'memberCap': _memberCap,
    'trialDays': _trialDays,
    'discount': _discount,
    'bookingCap': _bookingCap,
    'perks': _perks,
  };
  late final Map<String, Object?> _saved;

  Map<String, Object?> get _values => {
    for (final MapEntry(:key, :value) in _texts.entries) key: value.text,
    'earlyAccess': _earlyAccess,
    'membersOnly': _membersOnly,
  };

  @override
  void initState() {
    super.initState();
    _saved = _values;
    for (final controller in [_monthly, _annual, _discount, _typicalTicket]) {
      controller.addListener(_refreshHint);
    }
    for (final controller in _texts.values) {
      controller.addListener(keepDraft);
    }
  }

  @override
  Map<String, Object?>? get draftValues => draftChanges(_saved, _values);

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(() {
      for (final MapEntry(:key, value: controller) in _texts.entries) {
        if (values[key] case final String text) controller.text = text;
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

  void _refreshHint() => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didReset) return;
    _didReset = true;
    HostMembershipsController.planMutation.reset(ref);
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      _monthly,
      _annual,
      _memberCap,
      _trialDays,
      _discount,
      _bookingCap,
      _perks,
      _typicalTicket,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  HostMembershipPlanDraft get _draft {
    final discount = _optionalInt(_discount.text);
    return HostMembershipPlanDraft(
      name: _name.text,
      description: _description.text,
      monthlyPriceInPaise: _majorToMinor(_monthly.text),
      annualPriceInPaise: _majorToMinor(_annual.text),
      memberCap: _optionalInt(_memberCap.text),
      trialDays: _optionalInt(_trialDays.text) ?? 0,
      benefits: [
        if (discount != null && discount > 0)
          HostMembershipEventDiscount(discount.clamp(1, 100)),
        if (_earlyAccess) const HostMembershipEarlyAccess(),
        if (_membersOnly) const HostMembershipMembersOnlyAccess(),
      ],
      perks: _perks.text.split('\n'),
      maxUpcomingMemberPricedBookings: _optionalInt(_bookingCap.text),
      sortOrder: widget.plan?.sortOrder ?? 0,
    );
  }

  /// Closes once the command is done; a refusal says why and keeps the form.
  Future<void> _run(
    Future<void> Function(HostMembershipsController) action, {
    Future<void> Function()? then,
  }) async {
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = widget.plan;
    watchDraft('membership-plan/${widget.organizerId}/${plan?.id ?? 'new'}');
    final currencySymbol = NumberFormat.simpleCurrency(
      name: widget.currencyCode,
    ).currencySymbol;
    final mutation = ref.watch(HostMembershipsController.planMutation);
    final draft = _draft;
    final hint = hostMembershipPricingHint(
      monthlyPriceInPaise: draft.monthlyPriceInPaise,
      annualPriceInPaise: draft.annualPriceInPaise,
      typicalEventPriceInPaise: _majorToMinor(_typicalTicket.text),
      discountPercent: draft.benefits
          .whereType<HostMembershipEventDiscount>()
          .firstOrNull
          ?.percentOff,
    );
    final money = [FilteringTextInputFormatter.digitsOnly];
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
              onPressed: draft.isValid && !mutation.isPending
                  ? () => unawaited(
                      _run(
                        (c) => c.savePlan(draft: draft, existing: plan),
                        then: dropDraft,
                      ),
                    )
                  : null,
            ),
          ),
          body: CatchPageBody.screen(
            children: [
              if (mutation.hasError)
                CatchLocalizedErrorBanner.mutation(
                  mutation: mutation,
                  context: AppErrorContext.payments,
                ),
              CatchSection(
                children: [
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    key: const ValueKey('host-membership-plan-name'),
                    title: l10n.hostMembershipsPlanName,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanName,
                    controller: _name,
                    inputHint: l10n.hostMembershipsPlanNameHint,
                    textCapitalization: TextCapitalization.words,
                  ),
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostMembershipsPlanDescription,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanDescription,
                    controller: _description,
                    maxLines: 4,
                  ),
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    key: const ValueKey('host-membership-plan-monthly'),
                    title: l10n.hostMembershipsMonthlyPrice,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanPricesMonthlyAmountPaise,
                    controller: _monthly,
                    prefixText: currencySymbol,
                    keyboardType: TextInputType.number,
                    inputFormatters: money,
                    // The limits it names are in rupees.
                    helperText: widget.currencyCode == 'INR'
                        ? l10n.hostMembershipsPriceHelper
                        : null,
                  ),
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    key: const ValueKey('host-membership-plan-annual'),
                    title: l10n.hostMembershipsAnnualPrice,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanPricesAnnualAmountPaise,
                    controller: _annual,
                    prefixText: currencySymbol,
                    keyboardType: TextInputType.number,
                    inputFormatters: money,
                  ),
                ],
              ),
              CatchSection(
                title: l10n.hostMembershipsBenefitsTitle,
                children: [
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    key: const ValueKey('host-membership-plan-discount'),
                    title: l10n.hostMembershipsDiscount,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanBenefitsItemsPercentOff,
                    controller: _discount,
                    suffixText: '%',
                    keyboardType: TextInputType.number,
                    inputFormatters: money,
                    helperText: l10n.hostMembershipsDiscountHelper,
                  ),
                  CatchField.toggle(
                    copy: catchFieldCopy(l10n),
                    title: l10n.membershipsBenefitEarlyAccess,
                    body: l10n.hostMembershipsEarlyAccessBody,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanBenefitsItemsType,
                    value: _earlyAccess,
                    onChanged: (value) => _edit(() => _earlyAccess = value),
                  ),
                  CatchField.toggle(
                    copy: catchFieldCopy(l10n),
                    title: l10n.membershipsBenefitMembersOnly,
                    body: l10n.hostMembershipsMembersOnlyBody,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanBenefitsItemsType,
                    value: _membersOnly,
                    onChanged: (value) => _edit(() => _membersOnly = value),
                  ),
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostMembershipsPerks,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanPerksItems,
                    controller: _perks,
                    maxLines: 6,
                    helperText: l10n.hostMembershipsPerksHelper,
                  ),
                ],
              ),
              CatchSection(
                title: l10n.hostMembershipsLimitsTitle,
                children: [
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostMembershipsMemberCap,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanMemberCap,
                    controller: _memberCap,
                    keyboardType: TextInputType.number,
                    inputFormatters: money,
                    helperText: l10n.hostMembershipsMemberCapHelper,
                  ),
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostMembershipsBookingCap,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanLimitsMaxUpcomingMemberPricedBookings,
                    controller: _bookingCap,
                    keyboardType: TextInputType.number,
                    inputFormatters: money,
                    helperText: l10n.hostMembershipsBookingCapHelper,
                  ),
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostMembershipsTrialDays,
                    contract: CatchContractConstraints
                        .manageHostMembershipPlansCallablePayloadPlanTrialDays,
                    controller: _trialDays,
                    keyboardType: TextInputType.number,
                    inputFormatters: money,
                  ),
                ],
              ),
              CatchSection(
                title: l10n.hostMembershipsPricingHintTitle,
                children: [
                  CatchField.input(
                    copy: catchFieldCopy(l10n),
                    key: const ValueKey('host-membership-plan-typical-ticket'),
                    title: l10n.hostMembershipsTypicalTicket,
                    contractExemption:
                        'Advisory pricing-hint input; never saved or sent.',
                    controller: _typicalTicket,
                    prefixText: currencySymbol,
                    keyboardType: TextInputType.number,
                    inputFormatters: money,
                  ),
                  if (hint != HostMembershipPricingHint.none)
                    CatchField.content(
                      copy: catchFieldCopy(l10n),
                      key: const ValueKey('host-membership-pricing-hint'),
                      title: hint == HostMembershipPricingHint.belowTypicalSpend
                          ? l10n.hostMembershipsPricingHintLow
                          : l10n.hostMembershipsPricingHintHealthy,
                      body: l10n.hostMembershipsPricingHintBody(
                        events: hostMembershipPricingHintEventsPerMonth,
                      ),
                      bodyMaxLines: 6,
                      tone: hint == HostMembershipPricingHint.belowTypicalSpend
                          ? CatchFieldTone.danger
                          : CatchFieldTone.normal,
                      icon: CatchIcons.tip,
                    ),
                ],
              ),
              if (plan != null && plan.status == HostMembershipPlanStatus.draft)
                CatchSection(
                  children: [
                    CatchField.action(
                      copy: catchFieldCopy(l10n),
                      key: const ValueKey('host-membership-plan-publish'),
                      title: l10n.hostMembershipsPublishPlan,
                      body: l10n.hostMembershipsPublishPlanBody,
                      icon: CatchIcons.announce,
                      onTap: mutation.isPending
                          ? null
                          : () =>
                                unawaited(_run((c) => c.publishPlan(plan.id))),
                    ),
                  ],
                ),
              if (plan != null &&
                  plan.status != HostMembershipPlanStatus.archived)
                CatchSection(
                  children: [
                    CatchField.action(
                      copy: catchFieldCopy(l10n),
                      title: l10n.hostMembershipsArchivePlan,
                      body: l10n.hostMembershipsArchivePlanBody,
                      tone: CatchFieldTone.danger,
                      icon: CatchIcons.archive,
                      onTap: mutation.isPending
                          ? null
                          : () =>
                                unawaited(_run((c) => c.archivePlan(plan.id))),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
