import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy_defaults.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_host_app/create/widgets/event_age_range_field.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/forms/saved_when_left.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef EventPolicyDefaultsUpdate =
    EventPolicyDefaults Function(EventPolicyDefaults current);

enum _PolicyField { maxMen, maxWomen }

final _limits = <Object, CatchFieldLimits>{
  _PolicyField.maxMen: CatchContractConstraints
      .createOrganizerCallablePayloadHostDefaultsEventPolicyMaxMen
      .limits,
  _PolicyField.maxWomen: CatchContractConstraints
      .createOrganizerCallablePayloadHostDefaultsEventPolicyMaxWomen
      .limits,
};

/// Who can come to a new event: the activity, how people get in, separate
/// caps, demand pricing and ages. Each change saves on its own, a typed one
/// once its box is left.
class OrganizerPolicyDefaultsCard extends StatefulWidget {
  const OrganizerPolicyDefaultsCard({
    super.key,
    required this.defaults,
    required this.currencyCode,
    required this.onChanged,
    this.activityKind,
    this.onActivityChanged,
    this.canPrice = true,
  }) : assert(
         (activityKind == null) == (onActivityChanged == null),
         'activityKind and onActivityChanged must be provided together',
       );

  final EventPolicyDefaults defaults;
  final String currencyCode;
  final ValueChanged<EventPolicyDefaultsUpdate> onChanged;
  final ActivityKind? activityKind;
  final ValueChanged<ActivityKind>? onActivityChanged;

  /// Whether this account may change prices; without it demand pricing is
  /// left out.
  final bool canPrice;

  @override
  State<OrganizerPolicyDefaultsCard> createState() =>
      _PolicyDefaultsCardState();
}

class _PolicyDefaultsCardState extends State<OrganizerPolicyDefaultsCard> {
  late final TextEditingController _minAgeController = TextEditingController(
    text: _optionalIntText(
      widget.defaults.minAge == 0 ? null : widget.defaults.minAge,
    ),
  );
  late final TextEditingController _maxAgeController = TextEditingController(
    text: _optionalIntText(
      widget.defaults.maxAge == 99 ? null : widget.defaults.maxAge,
    ),
  );

  @override
  void didUpdateWidget(covariant OrganizerPolicyDefaultsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final defaults = widget.defaults;
    if (oldWidget.defaults.minAge != defaults.minAge) {
      _setText(
        _minAgeController,
        _optionalIntText(defaults.minAge == 0 ? null : defaults.minAge),
      );
    }
    if (oldWidget.defaults.maxAge != defaults.maxAge) {
      _setText(
        _maxAgeController,
        _optionalIntText(defaults.maxAge == 99 ? null : defaults.maxAge),
      );
    }
  }

  @override
  void dispose() {
    _minAgeController.dispose();
    _maxAgeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final defaults = widget.defaults;
    final caps =
        defaults.admissionPreset == EventAdmissionDefaultPreset.fixedCohortCaps;
    // Separate caps are a switch on open events, not a way in of their own.
    final admission = caps
        ? EventAdmissionDefaultPreset.openCapacity
        : defaults.admissionPreset;
    String? tooFew(int? most) =>
        most != null && most < 1 ? l10n.sharedValidationMinimumOne : null;
    return CatchFormScope(
      limits: _limits,
      child: CatchSectionList(
        emptyStateOmitted: true,
        children: [
          CatchSection(
            title: l10n.hostsOrganizerHostDefaultsStepTextDefaultEventPolicy,
            children: [
              if (widget.activityKind case final activityKind?)
                CatchChoiceField<ActivityKind>(
                  label: l10n.hostsOrganizerHostDefaultsStepTextDefaultActivity,
                  value: activityKind,
                  options: [
                    for (final value in ActivityKind.eventCreationDefaults)
                      CatchSelectionMenuItem(value: value, label: value.label),
                  ],
                  onChanged: (picked) => widget.onActivityChanged!(picked!),
                ),
              CatchChoiceField<EventAdmissionDefaultPreset>(
                key: const ValueKey<String>('organizer-default-admission'),
                label: l10n.hostsOrganizerHostDefaultsStepLabelAdmissionFormat,
                value: admission,
                options: [
                  for (final preset in const [
                    EventAdmissionDefaultPreset.openCapacity,
                    EventAdmissionDefaultPreset.inviteOnly,
                    EventAdmissionDefaultPreset.balancedSingles,
                  ])
                    CatchSelectionMenuItem(
                      value: preset,
                      label: preset.label(l10n),
                      sublabel: preset.description(l10n),
                    ),
                ],
                help: admission.description(l10n),
                onChanged: (preset) => _emit(
                  (current) => current.copyWith(
                    admissionPreset: preset!,
                    dynamicPricingEnabled:
                        preset == EventAdmissionDefaultPreset.balancedSingles &&
                        current.dynamicPricingEnabled,
                  ),
                ),
              ),
            ],
          ),
          if (admission == EventAdmissionDefaultPreset.openCapacity)
            CatchSection(
              children: [
                CatchSettingRow(
                  key: const ValueKey<String>('policy-separate-caps'),
                  title: l10n.hostsOrganizerHostDefaultsStepTitleCohortCaps,
                  support: l10n
                      .hostsOrganizerHostDefaultsStepBodyOptionallyPrefillStraightMen,
                  contract: CatchContractConstraints
                      .mobileFormStateEventCohortCapsEnabled,
                  value: caps,
                  onChanged: (on) => _emit(
                    (current) => current.copyWith(
                      admissionPreset: on
                          ? EventAdmissionDefaultPreset.fixedCohortCaps
                          : EventAdmissionDefaultPreset.openCapacity,
                    ),
                  ),
                ),
              ],
            ),
          if (caps)
            CatchSection(
              children: [
                SavedWhenLeft<int?>(
                  key: const ValueKey<String>('policy-max-men'),
                  value: defaults.maxMen,
                  problem: tooFew,
                  onSave: (most) =>
                      _emit((current) => current.copyWith(maxMen: most)),
                  builder: (most, onChanged, error) => CatchNumberField(
                    field: _PolicyField.maxMen,
                    label:
                        l10n.hostsOrganizerHostDefaultsStepTitleMaxStraightMen,
                    value: most,
                    onChanged: (number) => onChanged?.call(number?.toInt()),
                    error: error,
                  ),
                ),
                SavedWhenLeft<int?>(
                  key: const ValueKey<String>('policy-max-women'),
                  value: defaults.maxWomen,
                  problem: tooFew,
                  onSave: (most) =>
                      _emit((current) => current.copyWith(maxWomen: most)),
                  builder: (most, onChanged, error) => CatchNumberField(
                    field: _PolicyField.maxWomen,
                    label: l10n
                        .hostsOrganizerHostDefaultsStepTitleMaxStraightWomen,
                    value: most,
                    onChanged: (number) => onChanged?.call(number?.toInt()),
                    error: error,
                  ),
                ),
              ],
            ),
          if (widget.canPrice &&
              admission == EventAdmissionDefaultPreset.balancedSingles) ...[
            CatchSection(
              children: [
                CatchSettingRow(
                  key: const ValueKey<String>('policy-demand-pricing'),
                  title: l10n.hostsOrganizerHostDefaultsStepTitleDemandPricing,
                  support: l10n
                      .hostsOrganizerHostDefaultsStepBodyPrefillDynamicPricingControls,
                  contract: CatchContractConstraints
                      .createOrganizerCallablePayloadHostDefaultsEventPolicyDynamicPricingEnabled,
                  value: defaults.dynamicPricingEnabled,
                  onChanged: (on) => _emit(
                    (current) => current.copyWith(
                      dynamicPricingEnabled: on,
                      dynamicPricingStepInPaise: on
                          ? current.dynamicPricingStepInPaise ?? 25000
                          : null,
                      dynamicPricingMaxInPaise: on
                          ? current.dynamicPricingMaxInPaise ?? 150000
                          : null,
                    ),
                  ),
                ),
              ],
            ),
            if (defaults.dynamicPricingEnabled)
              CatchSection(
                children: [
                  _DemandAmountField(
                    key: const ValueKey<String>('policy-demand-step'),
                    label: l10n.hostsOrganizerHostDefaultsStepTitleStep,
                    amount: defaults.dynamicPricingStepInPaise,
                    currency: widget.currencyCode,
                    onSave: (amount) => _emit(
                      (current) =>
                          current.copyWith(dynamicPricingStepInPaise: amount),
                    ),
                  ),
                  _DemandAmountField(
                    key: const ValueKey<String>('policy-demand-max'),
                    label: l10n.hostsOrganizerHostDefaultsStepTitleMax,
                    amount: defaults.dynamicPricingMaxInPaise,
                    currency: widget.currencyCode,
                    onSave: (amount) => _emit(
                      (current) =>
                          current.copyWith(dynamicPricingMaxInPaise: amount),
                    ),
                  ),
                ],
              ),
          ],
          CatchSection(
            children: [
              EventAgeRangeField(
                minAgeController: _minAgeController,
                maxAgeController: _maxAgeController,
                minimumContract: CatchContractConstraints
                    .createOrganizerCallablePayloadHostDefaultsEventPolicyMinAge,
                maximumContract: CatchContractConstraints
                    .createOrganizerCallablePayloadHostDefaultsEventPolicyMaxAge,
                onChangeEnd: (minAge, maxAge) => _emit(
                  (current) => current.copyWith(minAge: minAge, maxAge: maxAge),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _emit(EventPolicyDefaultsUpdate update) => widget.onChanged(update);
}

/// One of the two amounts a price that follows demand needs.
class _DemandAmountField extends StatelessWidget with CatchOutlinedField {
  const _DemandAmountField({
    super.key,
    required this.label,
    required this.amount,
    required this.currency,
    required this.onSave,
  });

  final String label;
  final int? amount;
  final String currency;
  final ValueChanged<int?> onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SavedWhenLeft<int?>(
      value: amount,
      onSave: onSave,
      problem: (amount) => switch (amount) {
        null => l10n.sharedValidationRequired,
        0 => l10n.sharedValidationMinimumOne,
        final amount when amount > createHighestPriceMinor =>
          l10n.hostCreatePriceTooHigh(
            price: EventFormatters.priceInPaise(
              createHighestPriceMinor,
              currencyCode: currency,
            ),
          ),
        _ => null,
      },
      builder: (amount, onChanged, error) => CatchMoneyField(
        // No contract: the highest price is checked above.
        label: label,
        currency: fieldCurrency(currency),
        amount: amount,
        onChanged: onChanged,
        error: error,
      ),
    );
  }
}

extension on EventAdmissionDefaultPreset {
  String label(AppLocalizations l10n) => switch (this) {
    EventAdmissionDefaultPreset.openCapacity =>
      l10n.hostsOrganizerHostDefaultsStepLabelOpen,
    EventAdmissionDefaultPreset.inviteOnly =>
      l10n.hostsOrganizerHostDefaultsStepLabelInvite,
    EventAdmissionDefaultPreset.balancedSingles =>
      l10n.hostsOrganizerHostDefaultsStepLabelBalanced,
    EventAdmissionDefaultPreset.fixedCohortCaps =>
      l10n.hostsOrganizerHostDefaultsStepLabelOpen,
  };

  String description(AppLocalizations l10n) => switch (this) {
    EventAdmissionDefaultPreset.openCapacity =>
      l10n.hostsOrganizerHostDefaultsStepDescriptionAnyoneEligibleCanBook,
    EventAdmissionDefaultPreset.inviteOnly =>
      l10n.hostsOrganizerHostDefaultsStepDescriptionNewInviteOnlyEvents,
    EventAdmissionDefaultPreset.balancedSingles =>
      l10n.hostsOrganizerHostDefaultsStepDescriptionStraightMenAndWomen,
    EventAdmissionDefaultPreset.fixedCohortCaps =>
      l10n.hostsOrganizerHostDefaultsStepDescriptionNewEventsStartOpen,
  };
}

String _optionalIntText(int? value) => value == null ? '' : value.toString();

void _setText(TextEditingController controller, String value) {
  if (controller.text == value) return;
  controller.text = value;
}
