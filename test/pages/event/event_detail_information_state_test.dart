import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_information_state.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  test('a run says how far and how fast; other activities do not', () {
    final run = eventDetailInformationRowsFrom(
      event: buildEvent(),
      l10n: _l10n,
    );
    expect(run.first.title, '5.0 km easy social run');

    final dinner = eventDetailInformationRowsFrom(
      event: buildEvent(
        eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.dinner),
      ),
      l10n: _l10n,
    );
    expect(dinner.map((row) => row.title), isNot(contains(contains('km'))));
  });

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
    );

    expect(rows.last.title, 'Demand pricing');
    // How the host balances a room is not the page's to say.
    expect(
      rows.map((row) => '${row.title} ${row.body}'.toLowerCase()).join(' '),
      allOf(isNot(contains('singles')), isNot(contains('straight'))),
    );
  });

  test('waitlist copy follows the configured mode', () {
    List<String> titlesFor(EventWaitlistMode mode) => [
      for (final row in eventDetailInformationRowsFrom(
        event: buildEvent(
          eventFormat: EventFormatSnapshot.fromActivityKind(
            ActivityKind.dinner,
          ),
          eventPolicy: EventPolicyBundle(
            admissionPolicy: EventAdmissionPolicy.open(
              capacityLimit: 12,
              waitlistPolicy: EventWaitlistPolicy(mode: mode),
            ),
            pricingPolicy: const EventPricingPolicy.fixed(
              MoneyAmount.inPaise(0),
            ),
          ),
        ),
        l10n: _l10n,
      ))
        row.title,
    ];

    expect(titlesFor(EventWaitlistMode.broadcastFirstComeFirstServed), [
      'If it fills, spots reopen',
    ]);
    expect(titlesFor(EventWaitlistMode.manualReview), [
      'Host-managed waitlist',
    ]);
    expect(titlesFor(EventWaitlistMode.disabled), isEmpty);
  });
}
