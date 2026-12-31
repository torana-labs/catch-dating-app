import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_information_state.dart';
import 'package:catch_pages/event/event_price_copy.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  test('a price that can move says so', () {
    final rows = eventDetailInformationRowsFrom(
      event: buildEvent(
        eventPolicy: EventPolicyBundle.demandPricedBalancedSinglesEvent(
          capacityLimit: 16,
          basePriceInPaise: 12000,
          stepAdjustmentInPaise: 1000,
          maxAdjustmentInPaise: 3000,
        ),
      ),
      l10n: _l10n,
      showsWaitlist: false,
    );

    expect(rows.single.title, 'Demand pricing');
    // How the host balances a room is not the page's to say.
    expect(
      rows.map((row) => '${row.title} ${row.body}'.toLowerCase()).join(' '),
      allOf(isNot(contains('singles')), isNot(contains('straight'))),
    );
  });

  test('an early-bird price says it goes up, never by how much', () {
    List<EventDetailFactRow> rowsFor(Event event) =>
        eventDetailInformationRowsFrom(
          event: event,
          l10n: _l10n,
          showsWaitlist: false,
        );
    // What a guest reads: the price now, and whether it can still go up.
    final event = buildEvent(priceInPaise: 60000);
    final rows = rowsFor(event.copyWith(priceRisesAsPlacesFill: true));
    expect(rows.single.body, 'The price goes up as places fill.');
    expect(rowsFor(event.copyWith(priceRisesAsPlacesFill: false)), isEmpty);
    expect(rowsFor(event), isEmpty);

    // A team member reads the event itself, so the app works it out.
    final team = buildEvent(
      priceInPaise: 50000,
      capacityLimit: 40,
      bookedCount: 12,
      eventPolicy:
          EventPolicyBundle.openEvent(
            capacityLimit: 40,
            basePriceInPaise: 50000,
          ).withFillPricing(
            const EventFillPricing(
              step: MoneyAmount.inPaise(10000),
              maxIncrease: MoneyAmount.inPaise(20000),
              placesPerStep: 10,
            ),
          ),
    );
    expect(eventPriceLabel(_l10n, team), '₹600');
    expect(rowsFor(team).single.body, 'The price goes up as places fill.');
    expect(rowsFor(team.copyWith(bookedCount: 25)), isEmpty);
  });

  test('waitlist copy follows the configured mode, once it matters', () {
    List<EventDetailFactRow> rowsFor(
      EventWaitlistMode mode, {
      bool showsWaitlist = true,
    }) => eventDetailInformationRowsFrom(
      event: buildEvent(
        eventPolicy: EventPolicyBundle(
          admissionPolicy: EventAdmissionPolicy.open(
            capacityLimit: 12,
            waitlistPolicy: EventWaitlistPolicy(mode: mode),
          ),
          pricingPolicy: const EventPricingPolicy.fixed(MoneyAmount.inPaise(0)),
        ),
      ),
      l10n: _l10n,
      showsWaitlist: showsWaitlist,
    );

    expect(
      rowsFor(EventWaitlistMode.rankedOffer).single.title,
      _l10n.eventPageWaitlistTitle,
    );
    expect(
      rowsFor(EventWaitlistMode.broadcastFirstComeFirstServed).single.body,
      contains('notified together'),
    );
    expect(
      rowsFor(EventWaitlistMode.manualReview).single.body,
      contains('host reviews'),
    );
    expect(rowsFor(EventWaitlistMode.disabled), isEmpty);
    expect(
      rowsFor(EventWaitlistMode.rankedOffer, showsWaitlist: false),
      isEmpty,
    );
  });
}
