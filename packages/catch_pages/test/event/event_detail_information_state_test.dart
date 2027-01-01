import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_information_state.dart';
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

    expect(rows.single.title, 'The price changes with demand');
    // How the host balances a room is not the page's to say.
    expect(
      rows.map((row) => '${row.title} ${row.body}'.toLowerCase()).join(' '),
      allOf(isNot(contains('singles')), isNot(contains('straight'))),
    );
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
      contains('told at the same time'),
    );
    expect(
      rowsFor(EventWaitlistMode.manualReview).single.body,
      contains('host goes through'),
    );
    expect(rowsFor(EventWaitlistMode.disabled), isEmpty);
    expect(
      rowsFor(EventWaitlistMode.rankedOffer, showsWaitlist: false),
      isEmpty,
    );
  });
}
