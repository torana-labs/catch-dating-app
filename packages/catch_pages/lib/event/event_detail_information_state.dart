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

/// What a guest booking here needs beyond the page record: the distance and
/// pace of a run, what happens once it is full, and a price that can move.
/// Everything else on the page, cancelling included, is the record's.
List<EventDetailFactRow> eventDetailInformationRowsFrom({
  required Event event,
  required AppLocalizations l10n,
}) {
  final policy = event.effectiveEventPolicy;
  return [
    if (event.eventFormat.isDistanceBased)
      EventDetailFactRow(
        title: l10n
            .eventsEventDetailOverviewSectionVisiblecopyTostringasfixedKmTolowercaseTolowercase2(
              toStringAsFixed: event.distanceKm.toStringAsFixed(1),
              toLowerCase: event.pace.label.toLowerCase(),
              toLowerCase2: event.eventFormat.label.toLowerCase(),
            ),
        body: l10n.eventsEventDetailOverviewSectionVisiblecopyArriveReadyForThe,
      ),
    ..._waitlistRows(policy.admissionPolicy.waitlistPolicy, l10n),
    ..._pricingRows(
      policy.pricingPolicy,
      currencyCode: event.currency,
      l10n: l10n,
    ),
  ];
}

List<EventDetailFactRow> _waitlistRows(
  EventWaitlistPolicy policy,
  AppLocalizations l10n,
) {
  return switch (policy.mode) {
    EventWaitlistMode.disabled => const <EventDetailFactRow>[],
    EventWaitlistMode.rankedOffer => <EventDetailFactRow>[
      EventDetailFactRow(
        title: l10n.eventsEventDetailDesignPrimitivesTitleIfItFillsA,
        body: l10n.eventsEventDetailDesignPrimitivesDetailSpotsFreeUpIn,
      ),
    ],
    EventWaitlistMode.broadcastFirstComeFirstServed => <EventDetailFactRow>[
      EventDetailFactRow(
        title: l10n.eventsEventDetailInformationStateTitleIfItFillsSpotsReopen,
        body:
            l10n.eventsEventDetailInformationStateBodyEligiblePeopleAreNotified,
      ),
    ],
    EventWaitlistMode.manualReview => <EventDetailFactRow>[
      EventDetailFactRow(
        title: l10n.eventsEventDetailInformationStateTitleHostManagedWaitlist,
        body: l10n
            .eventsEventDetailInformationStateBodyTheHostReviewsWaitingRequests,
      ),
    ],
  };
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
