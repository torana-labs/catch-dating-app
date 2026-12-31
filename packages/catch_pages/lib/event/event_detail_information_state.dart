import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:flutter/foundation.dart';

/// One thing about taking part that the event's page record leaves out.
@immutable
class EventDetailFactRow {
  const EventDetailFactRow({required this.title, required this.body});

  final String title;
  final String body;
}

/// What a guest booking here needs beyond the page record: a price that can
/// move and, once the event is full ([showsWaitlist]), how places reopen.
/// Everything else on the page, cancelling included, is the record's.
List<EventDetailFactRow> eventDetailInformationRowsFrom({
  required Event event,
  required AppLocalizations l10n,
  required bool showsWaitlist,
}) {
  final policy = event.effectiveEventPolicy;
  final waitlist = !showsWaitlist
      ? null
      : switch (policy.admissionPolicy.waitlistPolicy.mode) {
          EventWaitlistMode.disabled => null,
          EventWaitlistMode.rankedOffer =>
            l10n.eventsEventDetailDesignPrimitivesDetailSpotsFreeUpIn,
          EventWaitlistMode.broadcastFirstComeFirstServed =>
            l10n.eventsEventDetailInformationStateBodyEligiblePeopleAreNotified,
          EventWaitlistMode.manualReview =>
            l10n.eventsEventDetailInformationStateBodyTheHostReviewsWaitingRequests,
        };
  return [
    if (waitlist != null)
      EventDetailFactRow(title: l10n.eventPageWaitlistTitle, body: waitlist),
    if (event.priceCanStillRise && !event.priceHiddenForGuests)
      EventDetailFactRow(
        title: l10n.eventPagePriceRisesTitle,
        body: l10n.eventPagePriceRises,
      ),
    ..._pricingRows(
      policy.pricingPolicy,
      currencyCode: event.currency,
      l10n: l10n,
    ),
  ];
}

List<EventDetailFactRow> _pricingRows(
  EventPricingPolicy policy, {
  required String currencyCode,
  required AppLocalizations l10n,
}) {
  final demandRules = policy.demandPricingRules
      .where(
        (rule) =>
            rule.stepAdjustment.inPaise != 0 || rule.maxAdjustment.inPaise != 0,
      )
      .toList(growable: false);
  final hasCohortAdjustments = policy.cohortAdjustments.values.any(
    (adjustment) => adjustment.inPaise != 0,
  );

  if (demandRules.isEmpty && !hasCohortAdjustments) {
    return const <EventDetailFactRow>[];
  }

  final isSingleDemandRule = demandRules.length == 1 && !hasCohortAdjustments;
  final body = isSingleDemandRule
      ? l10n.eventsEventDetailOverviewSectionVisiblecopyPriceCanIncreaseBy(
          step: EventFormatters.priceInPaise(
            demandRules.single.stepAdjustment.inPaise,
            currencyCode: currencyCode,
          ),
          max: EventFormatters.priceInPaise(
            demandRules.single.maxAdjustment.inPaise,
            currencyCode: currencyCode,
          ),
        )
      : l10n.eventsEventDetailOverviewSectionVisiblecopyPriceCanChangeBased;

  return <EventDetailFactRow>[
    EventDetailFactRow(
      title: isSingleDemandRule
          ? l10n.eventsEventDetailOverviewSectionTitleDemandPricing
          : l10n.eventsEventDetailInformationStateTitleVariablePricing,
      body: body,
    ),
  ];
}
