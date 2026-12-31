import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/create_tickets_body.dart'
    show createDefaultPlaces;
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Early-bird pricing for a paid event: the switch and, while it is on, what
/// the price goes up by, how often, and the most it can go up, with one
/// example worked out from the host's own numbers.
///
/// Demand pricing moves the price already, so while that is on the switch is
/// off and says why. Show it only where it is [offered].
class EarlyBirdPricingSection extends StatelessWidget {
  const EarlyBirdPricingSection({
    super.key,
    required this.state,
    required this.handlers,
    required this.currencySymbol,
  });

  final CreateFlowState state;
  final CreatePolicyHandlers handlers;
  final String currencySymbol;

  /// Only a paid event has a price that can go up.
  static bool offered(CreateFlowState state) => _priceOf(state) > 0;

  static int _priceOf(CreateFlowState state) =>
      parseMajorCurrencyAmountToMinorUnits(
        state.draft.price ?? '',
        currencyCode: createCurrencyOf(state),
      ) ??
      0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final draft = state.draft;
    final currency = createCurrencyOf(state);
    final price = _priceOf(state);
    final blocked =
        editAdmissionPreset(draft) == EventAdmissionPreset.balancedSingles &&
        draft.dynamicPricingEnabled;
    final frozen = !state.canChange;
    final on = draft.fillPricingEnabled && !blocked;
    final copy = catchFieldCopy(l10n);
    final disabled = <WidgetState>{if (frozen) WidgetState.disabled};
    final digits = [FilteringTextInputFormatter.digitsOnly];
    final wrong = state.problems.contains(CreateProblem.earlyBird);
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchIndexRow(
          title: l10n.hostEarlyBirdTitle,
          subtitle: blocked
              ? l10n.hostEarlyBirdBlocked
              : l10n.hostEarlyBirdBody,
          onTap: null,
          end: CatchRowEnd.control(
            CatchToggleInput(
              key: CreateEventFormKeys.earlyBirdToggle,
              value: on,
              contract: CatchContractConstraints
                  .mobileFormStateEventFillPricingEnabled,
              semanticLabel: l10n.hostEarlyBirdTitle,
              onChanged: frozen || blocked ? null : handlers.onEarlyBird,
            ),
          ),
        ),
        if (on) ...[
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g16,
            // Under Price and Places, on the same two columns.
            align: CatchStackAlign.baseline,
            children: [
              Expanded(
                child: CatchFieldLanes.single(
                  child: CatchField.input(
                    key: CreateEventFormKeys.earlyBirdStep,
                    copy: copy,
                    title: l10n.hostEarlyBirdStep,
                    titleMaxLines: 2,
                    contract: CatchContractConstraints
                        .updateEventCallablePayloadFieldsEventPolicyPricingFillPricingStepInPaise,
                    initialValue: draft.fillPricingStep ?? '',
                    prefixText: currencySymbol,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    states: disabled,
                    onChanged: handlers.onEarlyBirdStep,
                    errorText: wrong
                        ? positiveRequiredValidator(draft.fillPricingStep, l10n)
                        : null,
                  ),
                ),
              ),
              CatchFieldLanes.single(
                child: CatchStepperField(
                  inputKey: CreateEventFormKeys.earlyBirdPlaces,
                  copy: copy,
                  title: l10n.hostEarlyBirdPlaces,
                  contract: CatchContractConstraints
                      .updateEventCallablePayloadFieldsEventPolicyPricingFillPricingPlacesPerStep,
                  value: int.tryParse(draft.fillPricingPlaces ?? '') ?? 1,
                  min: 1,
                  // The most places the field above allows, so both columns
                  // line up.
                  max: state.edit == null ? 500 : 1000,
                  decreaseSemanticLabel: l10n.hostCreateFewerPlaces,
                  increaseSemanticLabel: l10n.hostCreateMorePlaces,
                  onChanged: frozen ? null : handlers.onEarlyBirdPlaces,
                ),
              ),
            ],
          ),
          CatchFieldLanes.single(
            child: CatchField.input(
              key: CreateEventFormKeys.earlyBirdMax,
              copy: copy,
              title: l10n.hostEarlyBirdMax,
              titleMaxLines: 2,
              contract: CatchContractConstraints
                  .updateEventCallablePayloadFieldsEventPolicyPricingFillPricingMaxIncreaseInPaise,
              initialValue: draft.fillPricingMax ?? '',
              prefixText: currencySymbol,
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              states: disabled,
              onChanged: handlers.onEarlyBirdMax,
              errorText: wrong ? _maxError(l10n, draft, currency) : null,
            ),
          ),
          if (_example(l10n, draft, price, currency) case final example?)
            CatchText(
              example,
              key: const ValueKey<String>('early-bird-example'),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
        ],
      ],
    );
  }

  static String? _maxError(
    AppLocalizations l10n,
    EventDraft draft,
    String currency,
  ) {
    final missing = positiveRequiredValidator(draft.fillPricingMax, l10n);
    if (missing != null) return missing;
    final step = parseMajorCurrencyAmountToMinorUnits(
      draft.fillPricingStep ?? '',
      currencyCode: currency,
    );
    final max = parseMajorCurrencyAmountToMinorUnits(
      draft.fillPricingMax ?? '',
      currencyCode: currency,
    );
    return step == null || max == null || max >= step
        ? null
        : l10n.hostEarlyBirdMaxTooLow(
            step: EventFormatters.priceInPaise(step, currencyCode: currency),
          );
  }

  static String? _example(
    AppLocalizations l10n,
    EventDraft draft,
    int price,
    String currency,
  ) {
    final fill = editEarlyBird(draft, currencyCode: currency);
    return fill == null
        ? null
        : earlyBirdExample(
            l10n,
            fill,
            priceInPaise: price,
            places: int.tryParse(draft.capacity ?? '') ?? createDefaultPlaces,
            currencyCode: currency,
          );
  }
}

/// What [fill] does to an event of [places] places at [priceInPaise], in one
/// line: the first price, the next one and when, and the last place's.
String earlyBirdExample(
  AppLocalizations l10n,
  EventFillPricing fill, {
  required int priceInPaise,
  required int places,
  required String currencyCode,
}) {
  String at(int taken) => EventFormatters.priceInPaise(
    priceInPaise + fill.increaseFor(taken).inPaise,
    currencyCode: currencyCode,
  );
  if (places <= fill.placesPerStep) {
    return l10n.hostEarlyBirdNever(places: places);
  }
  final next = at(fill.placesPerStep);
  final last = at(places - 1);
  return l10n.hostEarlyBirdExample(
    steps: next == last ? 1 : 2,
    start: at(0),
    places: fill.placesPerStep,
    next: next,
    last: last,
  );
}
