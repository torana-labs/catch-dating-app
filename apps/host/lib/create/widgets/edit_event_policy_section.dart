import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_host_app/create/widgets/event_age_range_field.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Who can come and on what terms: the admission format, the invite code,
/// cohort caps, demand pricing, the age range and the cancellation policy
/// of a paid event. Creating shows it on the tickets step in the
/// organizer's market currency; editing a saved event shows it in the
/// event's currency ([createCurrencyOf]), and once bookings lock the policy
/// it shows capacity, price, admission and cancellation read-only.
///
/// It reads the draft and writes through [handlers]; nothing here saves.
class EditEventPolicySection extends StatefulWidget {
  const EditEventPolicySection({
    super.key,
    required this.state,
    required this.handlers,
  });

  final CreateFlowState state;
  final CreatePolicyHandlers handlers;

  @override
  State<EditEventPolicySection> createState() => _EditEventPolicySectionState();
}

class _EditEventPolicySectionState extends State<EditEventPolicySection> {
  // The age slider keeps its own text controllers; the draft changes when a
  // drag ends.
  late final _minAge = TextEditingController(
    text: widget.state.draft.minAge ?? '',
  );
  late final _maxAge = TextEditingController(
    text: widget.state.draft.maxAge ?? '',
  );

  @override
  void dispose() {
    _minAge.dispose();
    _maxAge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final handlers = widget.handlers;
    final edit = state.edit;
    final l10n = context.l10n;
    if (edit != null && edit.policyLocked) {
      // Guests have booked: what the policy is, and that it is locked.
      final event = edit.event;
      final policy = event.effectiveEventPolicy;
      return CatchSection(
        key: const ValueKey<String>('edit-policy-locked'),
        footer: CatchText(
          l10n.hostsEditHostedEventScreenTextCapacityPricingAdmissionAnd,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        children: [
          CatchFactRow(
            label: l10n.hostsEditHostedEventScreenLabelCapacity,
            value: l10n.hostsEditHostedEventScreenVisiblecopyCapacitylimit(
              capacityLimit: event.capacityLimit,
            ),
          ),
          CatchFactRow(
            label: l10n.hostsEditHostedEventScreenLabelPrice,
            value: event.isFree
                ? l10n.hostsEditHostedEventScreenVisiblecopyFree
                : EventFormatters.priceInPaise(
                    event.priceInPaise,
                    currencyCode: event.currency,
                  ),
          ),
          CatchFactRow(
            label: l10n.hostsEditHostedEventScreenLabelAdmission,
            value: editAdmissionPresetForPolicy(policy).title(l10n),
          ),
          CatchFactRow(
            label: l10n.hostsEditHostedEventScreenLabelCancellation,
            value: policy.cancellationPolicy.title,
          ),
          if (policy.usesCrossPathsPairInventory)
            CatchFactRow(
              label: l10n.hostsEventPolicyStepTitleCrossPathsPairs,
              value:
                  '${policy.admissionPolicy.crossPathsPairInventory.reservedPairCapacity}',
            ),
        ],
      );
    }
    final draft = state.draft;
    final locked = state.locked;
    final problems = state.problems;
    // A new event is priced in the currency the create flow sends.
    final currency = fieldCurrency(createCurrencyOf(state));
    int? minor(String? amount) =>
        createPriceMinor(amount, currencyCode: currency.code);
    String major(int? amount) =>
        minorCurrencyAmountInputText(amount, currencyCode: currency.code);
    final preset = editAdmissionPreset(draft);
    final capped = editCohortCapsEnabled(draft);
    final balanced = preset == EventAdmissionPreset.balancedSingles;
    final price = minor(draft.price);
    final cancellation = editCancellationPolicy(draft);
    final priceProblem = problems.contains(CreateProblem.demandPricing);
    final capProblem = problems.contains(CreateProblem.cohortCaps);
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          dividers: CatchSectionPlacement.none,
          children: [
            CatchChoiceField<EventAdmissionPreset>(
              key: const ValueKey<String>('create-admission'),
              label: l10n.hostsEditHostedEventScreenLabelAdmissionFormat,
              value: preset,
              options: [
                for (final option in EventAdmissionPreset.values)
                  CatchSelectionMenuItem(
                    value: option,
                    label: option.title(l10n),
                    sublabel: option.description(l10n),
                  ),
              ],
              onChanged: locked
                  ? null
                  : (option) => handlers.onAdmission(option!),
              help: preset.description(l10n),
            ),
            if (preset == EventAdmissionPreset.inviteOnly)
              CatchTextField(
                // An edit's current code arrives after the first frame.
                key: ValueKey<String>(
                  edit == null
                      ? 'create-invite-code'
                      : 'edit-invite-code-${edit.inviteCodeSeed}',
                ),
                field: CreateField.inviteCode,
                label: l10n.hostsEditHostedEventScreenTitleInviteCode,
                mode: CatchTextFieldMode.code,
                example: l10n.hostsEditHostedEventScreenPlaceholderCatchDelhi,
                help: edit?.inviteCodeLoading ?? false
                    ? l10n.hostsEditHostedEventScreenTextLoadingCurrentInviteCode
                    : null,
                value: draft.inviteCode ?? '',
                onChanged: locked ? null : handlers.onInviteCode,
                error: problems.contains(CreateProblem.inviteCode)
                    ? inviteCodeValidator(draft.inviteCode, l10n)
                    : null,
              ),
          ],
        ),
        if (preset == EventAdmissionPreset.openCapacity) ...[
          CatchSection(
            children: [
              CatchSettingRow(
                key: CreateEventFormKeys.cohortCapsToggle,
                title: l10n.hostsEditHostedEventScreenTitleCohortCaps,
                support:
                    l10n.hostsEditHostedEventScreenBodyOptionallyCapStraightMen,
                value: capped,
                contract: CatchContractConstraints
                    .mobileFormStateEventCohortCapsEnabled,
                onChanged: locked ? null : handlers.onCohortCaps,
              ),
            ],
          ),
          if (capped)
            CatchSection(
              dividers: CatchSectionPlacement.none,
              children: [
                CatchNumberField(
                  key: CreateEventFormKeys.maxMen,
                  field: CreateField.maxMen,
                  label: l10n.hostsEditHostedEventScreenTitleMaxStraightMen,
                  optional: true,
                  value: int.tryParse(draft.maxMen ?? ''),
                  onChanged: locked
                      ? null
                      : (most) => handlers.onMaxMen('${most ?? ''}'),
                  error: capProblem
                      ? positiveOptionalValidator(draft.maxMen, l10n)
                      : null,
                ),
                CatchNumberField(
                  key: CreateEventFormKeys.maxWomen,
                  field: CreateField.maxWomen,
                  label: l10n.hostsEditHostedEventScreenTitleMaxStraightWomen,
                  optional: true,
                  value: int.tryParse(draft.maxWomen ?? ''),
                  onChanged: locked
                      ? null
                      : (most) => handlers.onMaxWomen('${most ?? ''}'),
                  error: capProblem
                      ? positiveOptionalValidator(draft.maxWomen, l10n)
                      : null,
                ),
              ],
            ),
        ],
        if (balanced) ...[
          CatchSection(
            children: [
              CatchSettingRow(
                key: CreateEventFormKeys.dynamicPricingToggle,
                title: l10n.hostsEditHostedEventScreenTitleDemandPricing,
                support: l10n.hostsEditHostedEventScreenBodyIncreasePriceForThe,
                value: draft.dynamicPricingEnabled,
                contract: CatchContractConstraints
                    .mobileFormStateEventDynamicPricingEnabled,
                onChanged: locked ? null : handlers.onDemandPricing,
              ),
            ],
          ),
          if (draft.dynamicPricingEnabled)
            CatchSection(
              dividers: CatchSectionPlacement.none,
              children: [
                CatchMoneyField(
                  key: CreateEventFormKeys.dynamicPricingStep,
                  field: CreateField.demandStep,
                  label: l10n.hostCreateDemandStep,
                  currency: currency,
                  amount: minor(draft.dynamicPricingStep),
                  onChanged: locked
                      ? null
                      : (amount) => handlers.onDemandStep(major(amount)),
                  error: priceProblem
                      ? positiveRequiredValidator(
                          draft.dynamicPricingStep,
                          l10n,
                        )
                      : null,
                ),
                CatchMoneyField(
                  key: CreateEventFormKeys.dynamicPricingMax,
                  field: CreateField.demandMax,
                  label: l10n.hostCreateDemandMax,
                  currency: currency,
                  amount: minor(draft.dynamicPricingMax),
                  onChanged: locked
                      ? null
                      : (amount) => handlers.onDemandMax(major(amount)),
                  error: priceProblem
                      ? positiveRequiredValidator(draft.dynamicPricingMax, l10n)
                      : null,
                ),
              ],
            ),
        ],
        EventAgeRangeField(
          key: CreateEventFormKeys.minAge,
          minAgeController: _minAge,
          maxAgeController: _maxAge,
          enabled: !locked,
          minimumContract: CatchContractConstraints
              .updateEventCallablePayloadFieldsConstraintsMinAge,
          maximumContract: CatchContractConstraints
              .updateEventCallablePayloadFieldsConstraintsMaxAge,
          onChangeEnd: handlers.onAgeRange,
        ),
        if (price != null && price > 0)
          CatchSection(
            title: l10n.hostsEditHostedEventScreenLabelCancellationPolicy,
            dividers: CatchSectionPlacement.spaced,
            children: [
              for (final option in EventCancellationPolicyId.values)
                if (option.isApplicable)
                  CatchChoiceTile(
                    key: ValueKey<String>('create-cancellation-${option.name}'),
                    variant: CatchChoiceTileVariant.row,
                    title: policyFor(option).title,
                    subtitle: policyFor(option).attendeeSummary,
                    contract: CatchContractConstraints
                        .updateEventCallablePayloadFieldsEventPolicyCancellationPolicyId,
                    contractValue: option.name,
                    selected: option == cancellation,
                    onTap: locked
                        ? null
                        : () => handlers.onCancellationPolicy(option),
                  ),
            ],
          ),
        CatchText(
          l10n.hostsEditHostedEventScreenTextEditableUntilTheFirst,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}
