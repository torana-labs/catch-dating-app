import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_host_app/create/widgets/create_optional_section.dart';
import 'package:catch_host_app/create/widgets/early_bird_pricing_section.dart';
import 'package:catch_host_app/create/widgets/edit_event_policy_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The places a new event starts with.
const createDefaultPlaces = 30;

/// Who can come when tickets sell elsewhere, by the copy's admission name.
const _elsewhereAdmissions = {
  EventAdmissionPreset.openCapacity: 'open',
  EventAdmissionPreset.inviteOnly: 'invite',
};

/// Step three: where tickets are sold and the price beside the places, which
/// is all an event needs. A paid event can turn on early-bird pricing under
/// them. Who can come and on what terms (the admission
/// format with its invite code, cohort caps or demand pricing, the age range,
/// a paid event's cancellation policy, the waitlist and approval) is one row
/// that says how it stands until the host opens it. How payouts work closes
/// the step.
/// Selling elsewhere keeps the price, places and terms off the event and
/// asks only whether anyone can book or it is invite only. A
/// request-to-join format always asks the host, so its approval toggle
/// gives way to the format's note.
///
/// A new event is priced in the organizer's market currency, and its price
/// field shows that currency's symbol. Editing a saved event keeps the
/// price in the event's currency and adds [trailing] after the terms; once
/// bookings lock the policy, the terms show it read-only instead of the
/// price and places.
class CreateTicketsBody extends StatelessWidget {
  const CreateTicketsBody({
    super.key,
    required this.state,
    required this.onSellElsewhere,
    required this.onPrice,
    required this.onPlaces,
    required this.policy,
    this.onWaitlist,
    this.onApproveEach,
    this.onBookingLink,
    this.showTitle = false,
    this.trailing = const <Widget>[],
  });

  final CreateFlowState state;
  final ValueChanged<bool> onSellElsewhere;
  final ValueChanged<String> onPrice;
  final ValueChanged<int> onPlaces;

  /// The admission fields: who can come and on what terms.
  final CreatePolicyHandlers policy;
  final ValueChanged<bool>? onWaitlist;
  final ValueChanged<bool>? onApproveEach;

  /// The page where guests buy tickets when they are sold elsewhere.
  final ValueChanged<String>? onBookingLink;
  final bool showTitle;

  /// Fields an edit adds after the terms.
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final copy = catchFieldCopy(context.l10n);
    final draft = state.draft;
    final edit = state.edit;
    // The price field's symbol: a saved event's currency, else the
    // organizer's market currency.
    final symbol = NumberFormat.simpleCurrency(
      locale: Localizations.localeOf(context).toLanguageTag(),
      name: createCurrencyOf(state),
    ).currencySymbol;
    if (edit != null) {
      // A saved event: the price in its currency beside the places, then
      // the policy fields.
      final frozen = !state.canChange;
      final places = int.tryParse(draft.capacity ?? '') ?? createDefaultPlaces;
      return CatchStack(
        gap: CatchStackGap.g24,
        children: [
          if (showTitle)
            CatchText(
              context.l10n.hostCreateStepTitle(step: CreateStep.tickets.name),
              variant: CatchTextVariant.displaySection,
            ),
          if (!edit.policyLocked)
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g16,
              // As when creating: the places box keeps its own width.
              align: CatchStackAlign.baseline,
              children: [
                Expanded(
                  child: CatchFieldLanes.single(
                    child: CatchField.input(
                      key: CreateEventFormKeys.price,
                      copy: copy,
                      title: context.l10n.hostCreatePricePerPlace,
                      // Large text wraps the label instead of cutting it.
                      titleMaxLines: 2,
                      contract: CatchContractConstraints
                          .updateEventCallablePayloadFieldsPriceInPaise,
                      initialValue: draft.price ?? '',
                      prefixText: symbol,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(
                            context
                                .l10n
                                .hostsEditHostedEventScreenVisiblecopyDD,
                          ),
                        ),
                      ],
                      states: {if (frozen) WidgetState.disabled},
                      onChanged: onPrice,
                      errorText: state.problems.contains(CreateProblem.price)
                          ? context.l10n.hostCreatePriceNeeded
                          : null,
                    ),
                  ),
                ),
                CatchFieldLanes.single(
                  child: CatchStepperField(
                    inputKey: CreateEventFormKeys.capacity,
                    copy: copy,
                    title: context.l10n.hostCreatePlaces,
                    contract: CatchContractConstraints
                        .updateEventCallablePayloadFieldsCapacityLimit,
                    value: places,
                    min: 1,
                    max:
                        (CatchContractConstraints
                                    .updateEventCallablePayloadFieldsCapacityLimit
                                    .maximum ??
                                1000)
                            .toInt(),
                    decreaseSemanticLabel: context.l10n.hostCreateFewerPlaces,
                    increaseSemanticLabel: context.l10n.hostCreateMorePlaces,
                    onChanged: frozen ? null : onPlaces,
                  ),
                ),
              ],
            ),
          if (!edit.policyLocked && EarlyBirdPricingSection.offered(state))
            EarlyBirdPricingSection(
              state: state,
              handlers: policy,
              currencySymbol: symbol,
            ),
          EditEventPolicySection(state: state, handlers: policy),
          ...trailing,
        ],
      );
    }
    final elsewhere = draft.externalBookingMode;
    // A request-to-join format always asks; its note says so.
    final reviewed = editAdmissionPreset(draft).requiresReview;
    final invited =
        editAdmissionPreset(draft) == EventAdmissionPreset.inviteOnly;
    final places = int.tryParse(draft.capacity ?? '') ?? createDefaultPlaces;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        if (showTitle)
          CatchText(
            context.l10n.hostCreateStepTitle(step: CreateStep.tickets.name),
            variant: CatchTextVariant.displaySection,
          ),
        CatchPageTabBar<bool>.segmented(
          key: const ValueKey<String>('create-where-sold'),
          label: context.l10n.hostCreateWhereSold,
          options: [
            CatchOption(
              value: false,
              label: context.l10n.hostCreateSellOnCatch,
            ),
            CatchOption(
              value: true,
              label: context.l10n.hostCreateSellElsewhere,
            ),
          ],
          selected: elsewhere,
          onChanged: onSellElsewhere,
        ),
        if (elsewhere && onBookingLink != null)
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('create-booking-link'),
              copy: copy,
              title: context.l10n.hostCreateBookingLink,
              contract: CatchContractConstraints
                  .updatePrivateEventDetailsCallablePayloadDetailsExternalBookingValueUrl,
              initialValue: draft.externalEventUrl ?? '',
              placeholder: context.l10n.hostCreateBookingLinkHint,
              keyboardType: TextInputType.url,
              onChanged: onBookingLink!,
              errorText: state.problems.contains(CreateProblem.bookingLink)
                  ? context.l10n.hostCreateBookingLinkNeeded
                  : null,
            ),
          ),
        if (!elsewhere)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g16,
            // The two labels share a line and the two boxes under them
            // stand the same height. The places box keeps the width its
            // chips and number need, at any text size; the price takes the
            // rest.
            align: CatchStackAlign.baseline,
            children: [
              Expanded(
                child: CatchFieldLanes.single(
                  child: CatchField.input(
                    key: const ValueKey<String>('create-price'),
                    copy: copy,
                    title: context.l10n.hostCreatePricePerPlace,
                    // Large text wraps the label instead of cutting it.
                    titleMaxLines: 2,
                    contract: CatchContractConstraints
                        .updatePrivateEventDetailsCallablePayloadDetailsAdmissionTermsPriceInPaise,
                    initialValue: draft.price ?? '',
                    prefixText: symbol,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: onPrice,
                    errorText: state.problems.contains(CreateProblem.price)
                        ? context.l10n.hostCreatePriceNeeded
                        : null,
                  ),
                ),
              ),
              CatchFieldLanes.single(
                child: CatchStepperField(
                  inputKey: const ValueKey<String>('create-places'),
                  copy: copy,
                  title: context.l10n.hostCreatePlaces,
                  contractExemption:
                      'Places is a bounded whole number, not saved text.',
                  value: places,
                  min: 1,
                  max: 500,
                  decreaseSemanticLabel: context.l10n.hostCreateFewerPlaces,
                  increaseSemanticLabel: context.l10n.hostCreateMorePlaces,
                  onChanged: onPlaces,
                ),
              ),
            ],
          ),
        if (!elsewhere && EarlyBirdPricingSection.offered(state))
          EarlyBirdPricingSection(
            state: state,
            handlers: policy,
            currencySymbol: symbol,
          ),
        // Selling elsewhere keeps the two simple choices, saved as the
        // event's admission preference.
        if (elsewhere)
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                context.l10n.hostCreateWhoCanCome,
                variant: CatchTextVariant.labelAction,
              ),
              for (final MapEntry(key: preset, value: admission)
                  in _elsewhereAdmissions.entries)
                CatchChoiceTile(
                  key: ValueKey<String>('create-admission-$admission'),
                  variant: CatchChoiceTileVariant.row,
                  title: context.l10n.hostCreateAdmissionTitle(
                    admission: admission,
                  ),
                  subtitle: context.l10n.hostCreateAdmissionNote(
                    admission: admission,
                  ),
                  contract: CatchContractConstraints
                      .updatePrivateEventPreferencesCallablePayloadIntentsAdmissionPresetValue,
                  contractValue: preset.name,
                  selected:
                      invited == (preset == EventAdmissionPreset.inviteOnly),
                  onTap: () => policy.onAdmission(preset),
                ),
            ],
          ),
        if (!elsewhere)
          CreateOptionalSection(
            key: const ValueKey<String>('create-terms'),
            title: context.l10n.hostCreateWhoCanCome,
            summary: _termsSummary(context, state),
            // A field in here that needs an answer opens it.
            open: state.problems.any(_termsProblems.contains),
            child: CatchStack(
              gap: CatchStackGap.g24,
              children: [
                EditEventPolicySection(state: state, handlers: policy),
                CatchStack(
                  gap: CatchStackGap.none,
                  children: [
                    CatchIndexRow(
                      title: context.l10n.hostCreateWaitlist,
                      subtitle: context.l10n.hostCreateWaitlistBody,
                      onTap: null,
                      end: CatchRowEnd.control(
                        CatchToggleInput(
                          key: const ValueKey<String>('create-waitlist'),
                          value: state.waitlist,
                          semanticLabel: context.l10n.hostCreateWaitlist,
                          contractExemption:
                              'An event preference saved with the tickets step.',
                          onChanged: onWaitlist,
                        ),
                      ),
                    ),
                    if (!reviewed)
                      CatchIndexRow(
                        title: context.l10n.hostCreateApproveEach,
                        subtitle: context.l10n.hostCreateApproveEachBody,
                        onTap: null,
                        end: CatchRowEnd.control(
                          CatchToggleInput(
                            key: const ValueKey<String>('create-approve-each'),
                            value: state.approveEach,
                            semanticLabel: context.l10n.hostCreateApproveEach,
                            contractExemption:
                                'An event preference saved with the tickets step.',
                            onChanged: onApproveEach,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        if (!elsewhere)
          CatchNotice.inline(body: _payoutNotice(context, state.trial)),
      ],
    );
  }
}

const _termsProblems = {
  CreateProblem.inviteCode,
  CreateProblem.cohortCaps,
  CreateProblem.demandPricing,
};

/// Who can come as it stands: how they book, the ages, a paid event's
/// cancellation terms, and the waitlist.
String _termsSummary(BuildContext context, CreateFlowState state) {
  final l10n = context.l10n;
  final draft = state.draft;
  final admission = editAdmissionPreset(draft);
  final price = createPriceMinor(
    draft.price,
    currencyCode: createCurrencyOf(state),
  );
  final minAge = int.tryParse(draft.minAge ?? '') ?? 0;
  final maxAge = int.tryParse(draft.maxAge ?? '') ?? 0;
  return [
    admission.title(l10n),
    if (state.approveEach && !admission.requiresReview)
      l10n.hostCreateApproveEach,
    if (minAge > 0 || maxAge > 0)
      l10n.hostCreateTermsAges(
        ages: maxAge > 0 ? '$minAge–$maxAge' : '$minAge+',
      ),
    if (price != null && price > 0)
      l10n.hostCreateTermsCancellation(
        policy: policyFor(editCancellationPolicy(draft)).title,
      ),
    l10n.hostCreateTermsWaitlist(waitlist: state.waitlist ? 'on' : 'off'),
  ].join(' · ');
}

/// The fee note, with this organizer's own free days: the whole trial before
/// it starts, the days left while it runs, and nothing about free days once
/// it has ended or when the trial is not known.
String _payoutNotice(BuildContext context, HostTrialStatus? trial) {
  final l10n = context.l10n;
  final days = trial?.days;
  final daysLeft = trial?.daysLeft;
  final startsAt = trial?.startsAt;
  return switch (trial?.state) {
    HostTrialState.notStarted when days != null && days > 0 =>
      l10n.hostCreatePayoutNoticeNotStarted(days: days),
    HostTrialState.scheduled
        when daysLeft != null && daysLeft > 0 && startsAt != null =>
      l10n.hostCreatePayoutNoticeScheduled(
        days: daysLeft,
        date: DateFormat.yMMMd(
          Localizations.localeOf(context).toLanguageTag(),
        ).format(startsAt),
      ),
    HostTrialState.active when daysLeft != null && daysLeft > 0 =>
      l10n.hostCreatePayoutNoticeActive(days: daysLeft),
    _ => l10n.hostCreatePayoutNotice,
  };
}
