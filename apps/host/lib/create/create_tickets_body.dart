import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/validators.dart';
import 'package:catch_host_app/create/widgets/create_optional_section.dart';
import 'package:catch_host_app/create/widgets/edit_event_policy_section.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The places a new event starts with.
const createDefaultPlaces = 30;

/// Who can come when tickets sell elsewhere, by the copy's admission name.
const _elsewhereAdmissions = {
  EventAdmissionPreset.openCapacity: 'open',
  EventAdmissionPreset.inviteOnly: 'invite',
};

/// Step three: where tickets are sold and the price beside the places, which
/// is all an event needs. Who can come and on what terms (the admission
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
    final l10n = context.l10n;
    final draft = state.draft;
    final problems = state.problems;
    final edit = state.edit;
    // A saved event keeps its currency; a new one is priced in the
    // organizer's.
    final currency = fieldCurrency(createCurrencyOf(state));
    final elsewhere = edit == null && draft.externalBookingMode;
    final admission = editAdmissionPreset(draft);
    return CatchFormScope(
      limits: createFieldLimits,
      child: CatchSectionList(
        emptyStateOmitted: true,
        children: [
          if (showTitle)
            CatchText(
              l10n.hostCreateStepTitle(step: CreateStep.tickets.name),
              variant: CatchTextVariant.displaySection,
            ),
          if (edit == null || !edit.policyLocked)
            CatchSection(
              dividers: CatchSectionPlacement.none,
              children: [
                if (edit == null)
                  CatchControlField(
                    label: l10n.hostCreateWhereSold,
                    child: CatchPageTabBar<bool>.segmented(
                      key: const ValueKey<String>('create-where-sold'),
                      label: l10n.hostCreateWhereSold,
                      options: [
                        CatchOption(
                          value: false,
                          label: l10n.hostCreateSellOnCatch,
                        ),
                        CatchOption(
                          value: true,
                          label: l10n.hostCreateSellElsewhere,
                        ),
                      ],
                      selected: elsewhere,
                      onChanged: onSellElsewhere,
                    ),
                  ),
                if (elsewhere && onBookingLink != null)
                  CatchTextField(
                    key: const ValueKey<String>('create-booking-link'),
                    field: CreateField.bookingLink,
                    label: l10n.hostCreateBookingLink,
                    mode: CatchTextFieldMode.web,
                    example: l10n.hostCreateBookingLinkHint,
                    value: draft.externalEventUrl ?? '',
                    onChanged: onBookingLink,
                    error: problems.contains(CreateProblem.bookingLink)
                        ? l10n.hostCreateBookingLinkNeeded
                        : null,
                  ),
                if (!elsewhere) ...[
                  CatchMoneyField(
                    key: CreateEventFormKeys.price,
                    field: CreateField.price,
                    label: l10n.hostCreatePricePerPlace,
                    currency: currency,
                    amount: createPriceMinor(
                      draft.price,
                      currencyCode: currency.code,
                    ),
                    onChanged: state.locked
                        ? null
                        : (amount) => onPrice(
                            minorCurrencyAmountInputText(
                              amount,
                              currencyCode: currency.code,
                            ),
                          ),
                    error: problems.contains(CreateProblem.price)
                        ? l10n.hostCreatePriceNeeded
                        : problems.contains(CreateProblem.priceTooHigh)
                        ? CatchCopyScope.of(context).outsideLimits(
                            null,
                            EventFormatters.priceInPaise(
                              createHighestPriceMinor,
                              currencyCode: currency.code,
                            ),
                          )
                        : null,
                  ),
                  CatchStepperField(
                    inputKey: CreateEventFormKeys.capacity,
                    field: CreateField.places,
                    title: l10n.hostCreatePlaces,
                    value:
                        int.tryParse(draft.capacity ?? '') ??
                        createDefaultPlaces,
                    onChanged: state.locked ? null : onPlaces,
                  ),
                ],
              ],
            ),
          if (edit != null)
            EditEventPolicySection(state: state, handlers: policy)
          else if (elsewhere)
            // Selling elsewhere keeps the two simple choices, saved as the
            // event's admission preference.
            CatchSection(
              title: l10n.hostCreateWhoCanCome,
              dividers: CatchSectionPlacement.spaced,
              children: [
                for (final MapEntry(key: preset, value: name)
                    in _elsewhereAdmissions.entries)
                  CatchChoiceRow(
                    key: ValueKey<String>('create-admission-$name'),
                    title: l10n.hostCreateAdmissionTitle(admission: name),
                    support: l10n.hostCreateAdmissionNote(admission: name),
                    contract: CatchContractConstraints
                        .updatePrivateEventPreferencesCallablePayloadIntentsAdmissionPresetValue,
                    contractValue: preset.name,
                    selected:
                        (admission == EventAdmissionPreset.inviteOnly) ==
                        (preset == EventAdmissionPreset.inviteOnly),
                    onTap: () => policy.onAdmission(preset),
                  ),
              ],
            )
          else
            CreateOptionalSection(
              key: const ValueKey<String>('create-terms'),
              title: l10n.hostCreateWhoCanCome,
              summary: _termsSummary(context, state),
              // A field in here that needs an answer opens it.
              open: problems.any(_termsProblems.contains),
              child: CatchSectionList(
                emptyStateOmitted: true,
                children: [
                  EditEventPolicySection(state: state, handlers: policy),
                  CatchSection(
                    children: [
                      CatchSettingRow(
                        key: const ValueKey<String>('create-waitlist'),
                        title: l10n.hostCreateWaitlist,
                        support: l10n.hostCreateWaitlistBody,
                        value: state.waitlist,
                        contractExemption:
                            'An event preference saved with the tickets step.',
                        onChanged: onWaitlist,
                      ),
                      // A request-to-join format always asks; its note says so.
                      if (!admission.requiresReview)
                        CatchSettingRow(
                          key: const ValueKey<String>('create-approve-each'),
                          title: l10n.hostCreateApproveEach,
                          support: l10n.hostCreateApproveEachBody,
                          value: state.approveEach,
                          contractExemption:
                              'An event preference saved with the tickets step.',
                          onChanged: onApproveEach,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ...trailing,
          // Ticket sales cost nothing on a flat fee, nor in rupees of Nepal.
          if (edit == null &&
              !elsewhere &&
              !state.flatFee &&
              createCurrencyOf(state) != 'NPR')
            CatchNotice.inline(body: _payoutNotice(context, state.trial)),
        ],
      ),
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
        date: AppTimeFormatters.monthDayYear(startsAt),
      ),
    HostTrialState.active when daysLeft != null && daysLeft > 0 =>
      l10n.hostCreatePayoutNoticeActive(days: daysLeft),
    _ => l10n.hostCreatePayoutNotice,
  };
}
