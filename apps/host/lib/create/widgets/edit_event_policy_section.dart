import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_host_app/create/widgets/early_bird_pricing.dart';
import 'package:catch_host_app/create/widgets/event_age_range_field.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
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
    final copy = catchFieldCopy(l10n);
    if (edit != null && edit.policyLocked) {
      // Guests have booked: what the policy is, and that it is locked.
      final event = edit.event;
      final policy = event.effectiveEventPolicy;
      return CatchSection(
        key: const ValueKey<String>('edit-policy-locked'),
        title: l10n.hostsEditHostedEventScreenLabelEventPolicy,
        children: [
          CatchField.read(
            copy: copy,
            title: l10n.hostsEditHostedEventScreenTextPolicyLocked,
            body:
                l10n.hostsEditHostedEventScreenTextCapacityPricingAdmissionAnd,
            bodyMaxLines: 3,
            icon: CatchIcons.locked,
          ),
          CatchField.read(
            copy: copy,
            title: l10n.hostsEditHostedEventScreenLabelCapacity,
            valueText: l10n.hostsEditHostedEventScreenVisiblecopyCapacitylimit(
              capacityLimit: event.capacityLimit,
            ),
            icon: CatchIcons.people,
          ),
          CatchField.read(
            copy: copy,
            title: l10n.hostsEditHostedEventScreenLabelPrice,
            valueText: event.isFree
                ? l10n.hostsEditHostedEventScreenVisiblecopyFree
                : EventFormatters.priceInPaise(
                    event.priceInPaise,
                    currencyCode: event.currency,
                  ),
            icon: CatchIcons.payment,
          ),
          if (policy.pricingPolicy.fillPricing case final earlyBird?)
            CatchField.read(
              copy: copy,
              title: l10n.hostEarlyBirdTitle,
              body: earlyBirdExample(
                l10n,
                earlyBird,
                priceInPaise: event.priceInPaise,
                places: event.capacityLimit,
                currencyCode: event.currency,
              ),
              bodyMaxLines: 3,
              icon: CatchIcons.trend,
            ),
          CatchField.read(
            copy: copy,
            title: l10n.hostsEditHostedEventScreenLabelAdmission,
            valueText: editAdmissionPresetForPolicy(policy).title(l10n),
            icon: CatchIcons.checkIn,
          ),
          CatchField.read(
            copy: copy,
            title: l10n.hostsEditHostedEventScreenLabelCancellation,
            valueText: policy.cancellationPolicy.title,
            icon: CatchIcons.rules,
          ),
          if (policy.usesCrossPathsPairInventory)
            CatchField.read(
              copy: copy,
              title: l10n.hostsEventPolicyStepTitleCrossPathsPairs,
              valueText:
                  '${policy.admissionPolicy.crossPathsPairInventory.reservedPairCapacity}',
              icon: CatchIcons.people,
            ),
        ],
      );
    }
    final draft = state.draft;
    // A new event is priced in the currency the create flow sends.
    final currency = createCurrencyOf(state);
    final preset = editAdmissionPreset(draft);
    final cohortCaps = editCohortCapsEnabled(draft);
    final frozen = !state.canChange;
    final disabled = <WidgetState>{if (frozen) WidgetState.disabled};
    final digits = [FilteringTextInputFormatter.digitsOnly];
    final problems = state.problems;
    final price = parseMajorCurrencyAmountToMinorUnits(
      draft.price ?? '',
      currencyCode: currency,
    );
    final cancellation = editCancellationPolicy(draft);
    final earlyBird =
        draft.fillPricingEnabled &&
        !draft.dynamicPricingEnabled &&
        price != null &&
        price > 0;
    return CatchSection(
      title: l10n.hostsEditHostedEventScreenLabelEventPolicy,
      footer: CatchText(
        l10n.hostsEditHostedEventScreenTextEditableUntilTheFirst,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      children: [
        CatchField<EventAdmissionPreset>.optionCards(
          copy: copy,
          title: l10n.hostsEditHostedEventScreenLabelAdmissionFormat,
          contract: CatchContractConstraints
              .updateEventCallablePayloadFieldsEventPolicyAdmissionFormat,
          contractValueBuilder: (value) => switch (value) {
            EventAdmissionPreset.openCapacity => 'open',
            EventAdmissionPreset.inviteOnly => 'inviteOnly',
            EventAdmissionPreset.requestToJoin ||
            EventAdmissionPreset.requestToJoinMembersExempt => 'manualApproval',
            EventAdmissionPreset.balancedSingles => 'balancedRatio',
          },
          values: EventAdmissionPreset.values,
          itemTitleBuilder: (value) => value.title(l10n),
          itemDescriptionBuilder: (value) => value.description(l10n),
          selected: preset,
          onChanged: frozen ? null : handlers.onAdmission,
          icon: CatchIcons.checkIn,
        ),
        if (preset == EventAdmissionPreset.inviteOnly)
          CatchField.input(
            // An edit's current code arrives after the first frame.
            key: ValueKey<String>(
              edit == null
                  ? 'create-invite-code'
                  : 'edit-invite-code-${edit.inviteCodeSeed}',
            ),
            copy: copy,
            title: l10n.hostsEditHostedEventScreenTitleInviteCode,
            contract: CatchContractConstraints
                .updateEventCallablePayloadFieldsPrivateAccessInviteCode,
            initialValue: draft.inviteCode ?? '',
            placeholder: l10n.hostsEditHostedEventScreenPlaceholderCatchDelhi,
            helperText: edit?.inviteCodeLoading ?? false
                ? l10n.hostsEditHostedEventScreenTextLoadingCurrentInviteCode
                : null,
            icon: CatchIcons.locked,
            states: disabled,
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp(l10n.hostsEditHostedEventScreenVisiblecopyAZaZ09),
              ),
            ],
            onChanged: handlers.onInviteCode,
            errorText: problems.contains(CreateProblem.inviteCode)
                ? inviteCodeValidator(draft.inviteCode, l10n)
                : null,
          ),
        if (preset == EventAdmissionPreset.openCapacity) ...[
          // The explanation is several lines: the text comes first and the
          // switch sits on its own row under it, on the same left edge.
          Padding(
            key: const ValueKey<String>('policy-cohort-caps'),
            padding: const EdgeInsets.symmetric(
              vertical: CatchFieldTokens.rowVerticalPadding,
            ),
            child: CatchStack(
              gap: CatchStackGap.g8,
              align: CatchStackAlign.start,
              children: [
                CatchText(
                  l10n.hostsEditHostedEventScreenTitleCohortCaps,
                  variant: CatchTextVariant.titleRow,
                ),
                CatchText(
                  l10n.hostsEditHostedEventScreenBodyOptionallyCapStraightMen,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                CatchToggleInput(
                  key: CreateEventFormKeys.cohortCapsToggle,
                  value: cohortCaps,
                  contract: CatchContractConstraints
                      .mobileFormStateEventCohortCapsEnabled,
                  semanticLabel: l10n.hostsEditHostedEventScreenTitleCohortCaps,
                  onChanged: frozen ? null : handlers.onCohortCaps,
                ),
              ],
            ),
          ),
          if (cohortCaps) ...[
            CatchField.input(
              copy: copy,
              key: CreateEventFormKeys.maxMen,
              title: l10n.hostsEditHostedEventScreenTitleMaxStraightMen,
              contract: CatchContractConstraints
                  .updateEventCallablePayloadFieldsConstraintsMaxMen,
              labelMode: CatchFieldLabelTextMode.optional,
              initialValue: draft.maxMen ?? '',
              icon: CatchIcons.male,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              states: disabled,
              onChanged: handlers.onMaxMen,
              errorText: problems.contains(CreateProblem.cohortCaps)
                  ? positiveOptionalValidator(draft.maxMen, l10n)
                  : null,
            ),
            CatchField.input(
              copy: copy,
              key: CreateEventFormKeys.maxWomen,
              title: l10n.hostsEditHostedEventScreenTitleMaxStraightWomen,
              contract: CatchContractConstraints
                  .updateEventCallablePayloadFieldsConstraintsMaxWomen,
              labelMode: CatchFieldLabelTextMode.optional,
              initialValue: draft.maxWomen ?? '',
              icon: CatchIcons.female,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              states: disabled,
              onChanged: handlers.onMaxWomen,
              errorText: problems.contains(CreateProblem.cohortCaps)
                  ? positiveOptionalValidator(draft.maxWomen, l10n)
                  : null,
            ),
          ],
        ],
        if (preset.requiresReview)
          CatchField.read(
            copy: copy,
            title: preset.title(l10n),
            body: l10n.hostsEditHostedEventScreenTextRequestsAppearInHost,
            bodyMaxLines: 3,
            icon: CatchIcons.checkIn,
          ),
        if (preset == EventAdmissionPreset.balancedSingles) ...[
          CatchField.toggle(
            copy: copy,
            key: CreateEventFormKeys.dynamicPricingToggle,
            title: l10n.hostsEditHostedEventScreenTitleDemandPricing,
            contract: CatchContractConstraints
                .mobileFormStateEventDynamicPricingEnabled,
            // One rule moves a price at a time.
            body: earlyBird
                ? l10n.hostEarlyBirdBlocksDemand
                : l10n.hostsEditHostedEventScreenBodyIncreasePriceForThe,
            value: draft.dynamicPricingEnabled,
            onChanged: frozen || earlyBird ? null : handlers.onDemandPricing,
          ),
          if (draft.dynamicPricingEnabled) ...[
            CatchField.input(
              copy: copy,
              key: CreateEventFormKeys.dynamicPricingStep,
              title: l10n.hostsEditHostedEventScreenTitleStepCurrencycode(
                currencyCode: currency,
              ),
              contract: CatchContractConstraints
                  .updateEventCallablePayloadFieldsEventPolicyPricingDemandPricingRulesItemsStepAdjustmentInPaise,
              initialValue: draft.dynamicPricingStep ?? '',
              placeholder: '250',
              icon: CatchIcons.trend,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              states: disabled,
              onChanged: handlers.onDemandStep,
              errorText: problems.contains(CreateProblem.demandPricing)
                  ? positiveRequiredValidator(draft.dynamicPricingStep, l10n)
                  : null,
            ),
            CatchField.input(
              copy: copy,
              key: CreateEventFormKeys.dynamicPricingMax,
              title: l10n.hostsEditHostedEventScreenTitleMaxCurrencycode(
                currencyCode: currency,
              ),
              contract: CatchContractConstraints
                  .updateEventCallablePayloadFieldsEventPolicyPricingDemandPricingRulesItemsMaxAdjustmentInPaise,
              initialValue: draft.dynamicPricingMax ?? '',
              placeholder: '1500',
              icon: CatchIcons.pricing,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              states: disabled,
              onChanged: handlers.onDemandMax,
              errorText: problems.contains(CreateProblem.demandPricing)
                  ? positiveRequiredValidator(draft.dynamicPricingMax, l10n)
                  : null,
            ),
          ],
        ],
        EventAgeRangeField(
          key: CreateEventFormKeys.minAge,
          minAgeController: _minAge,
          maxAgeController: _maxAge,
          enabled: !frozen,
          minimumContract: CatchContractConstraints
              .updateEventCallablePayloadFieldsConstraintsMinAge,
          maximumContract: CatchContractConstraints
              .updateEventCallablePayloadFieldsConstraintsMaxAge,
          onChangeEnd: handlers.onAgeRange,
        ),
        if (price != null && price > 0)
          CatchField<EventCancellationPolicyId>.optionCards(
            copy: copy,
            title: l10n.hostsEditHostedEventScreenLabelCancellationPolicy,
            contract: CatchContractConstraints
                .updateEventCallablePayloadFieldsEventPolicyCancellationPolicyId,
            contractValueBuilder: (value) => value.name,
            values: EventCancellationPolicyId.values
                .where((value) => value.isApplicable)
                .toList(growable: false),
            itemTitleBuilder: (value) => policyFor(value).title,
            itemDescriptionBuilder: (value) => policyFor(value).attendeeSummary,
            selected: cancellation,
            onChanged: frozen ? null : handlers.onCancellationPolicy,
            icon: CatchIcons.rules,
          ),
      ],
    );
  }
}
