import 'package:catch_host_app/organizer/bill_body.dart';
import 'package:catch_host_app/organizer/bill_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

class _Calls {
  int retries = 0;
}

Future<_Calls> _pump(WidgetTester tester, OrganizerBillState state) async {
  final calls = _Calls();
  await pumpOrganizerBody(
    tester,
    OrganizerBillBody(state: state, onRetry: () => calls.retries++),
  );
  return calls;
}

void main() {
  testWidgets('the plan, the newest bill and every bill so far, with no '
      '${Brand.name} price and no way to pay', (tester) async {
    await _pump(
      tester,
      OrganizerBillState(
        currencyCode: 'INR',
        now: organizerNow,
        plan: HostPlanStatus.ticketing,
        bills: [
          organizerBill(),
          organizerBill(
            id: 'bill-sep',
            month: DateTime(2026, 9),
            status: HostOrganizerBillStatus.paid,
            commissionMinor: 1000000,
            capped: true,
          ),
          organizerBill(
            id: 'bill-aug',
            month: DateTime(2026, 8),
            status: HostOrganizerBillStatus.free,
            commissionMinor: 0,
          ),
        ],
      ),
    );

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.text('Ticketing plan'), findsOneWidget);
    expect(find.text('Due November 15'), findsOneWidget);
    expect(top('Your plan'), lessThan(top('Due November 15')));
    expect(top('Due November 15'), lessThan(top('All bills')));
    expect(find.text('Due'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    // App Store guideline 3.1.3(f): no platform price, cap, Pay or plan link.
    expect(find.text('₹7,400'), findsNothing);
    expect(find.text('₹10,000'), findsNothing);
    expect(find.textContaining('cap.'), findsNothing);
    expect(find.text('Compare plans'), findsNothing);
    expect(find.byKey(const ValueKey('payments-pay-bill')), findsNothing);
  });

  testWidgets('a refund credit is status text on the bill, never an amount', (
    tester,
  ) async {
    await _pump(
      tester,
      OrganizerBillState(
        currencyCode: 'INR',
        now: organizerNow,
        bills: [
          organizerBill(refundCreditAppliedMinor: 2500),
          organizerBill(
            id: 'bill-sep',
            month: DateTime(2026, 9),
            status: HostOrganizerBillStatus.free,
            commissionMinor: 0,
            refundCreditAppliedMinor: 5000,
            refundCreditCarriedMinor: 45000,
          ),
        ],
      ),
    );

    expect(find.textContaining('includes a refund credit'), findsOneWidget);
    expect(find.text('Covered by a refund credit'), findsOneWidget);
    // App Store guideline 3.1.3(f): no Catch amount for the credit.
    expect(find.textContaining('₹25'), findsNothing);
    expect(find.textContaining('₹450'), findsNothing);
  });

  testWidgets('the plan shows tools-only as status, never its price', (
    tester,
  ) async {
    await _pump(
      tester,
      OrganizerBillState(
        currencyCode: 'INR',
        now: organizerNow,
        bills: const [],
        plan: HostPlanStatus(
          kind: HostPlanKind.toolsOnly,
          state: HostPlanState.active,
          startsAt: DateTime(2026, 10),
          endsAt: DateTime(2027, 1, 8),
        ),
      ),
    );
    expect(find.text('Tools-only plan until Jan 8, 2027'), findsOneWidget);
    expect(find.text('No bills yet'), findsOneWidget);
  });

  testWidgets('only a bill to pay stands out', (tester) async {
    CatchSurface card() =>
        tester.widget(find.byKey(const ValueKey('payments-bill')));
    Future<void> show(List<HostOrganizerBill>? bills) => _pump(
      tester,
      OrganizerBillState(currencyCode: 'INR', now: organizerNow, bills: bills),
    );
    for (final due in [DateTime(2026, 11, 15), DateTime(2026, 11, 2)]) {
      await show([organizerBill(dueAt: due)]);
      expect(card().block, CatchSurfaceBlock.spotlight, reason: '$due');
    }
    for (final status in HostOrganizerBillStatus.values) {
      if (status == HostOrganizerBillStatus.sent) continue;
      await show([organizerBill(status: status)]);
      expect(card().block, CatchSurfaceBlock.tile, reason: status.name);
    }
    await show(null);
    expect(card().block, CatchSurfaceBlock.tile);
    await show(const []);
    expect(card().block, CatchSurfaceBlock.tile);
    expect(find.textContaining('No bills yet'), findsOneWidget);
  });

  testWidgets('failed bills offer a retry', (tester) async {
    final calls = await _pump(
      tester,
      OrganizerBillState(
        currencyCode: 'INR',
        now: organizerNow,
        plan: HostPlanStatus.ticketing,
        error: StateError('offline'),
      ),
    );

    expect(find.text('Ticketing plan'), findsOneWidget);
    expect(find.text('We couldn’t load your bills'), findsOneWidget);
    expect(find.textContaining('No bills yet'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(calls.retries, 1);
  });

  testWidgets('a plan that is read, or that failed, is never guessed', (
    tester,
  ) async {
    OrganizerBillState withoutPlan({required bool failed}) =>
        OrganizerBillState(
          currencyCode: 'INR',
          now: organizerNow,
          bills: [organizerBill()],
          planFailed: failed,
        );

    await _pump(tester, withoutPlan(failed: false));
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.byType(CatchSkeleton), findsOneWidget);
    expect(find.text('Ticketing plan'), findsNothing);
    expect(find.text('Try again'), findsNothing);

    final calls = await _pump(tester, withoutPlan(failed: true));
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.text('We couldn’t load your plan'), findsOneWidget);
    expect(find.text('Ticketing plan'), findsNothing);
    expect(find.text('Due November 15'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(calls.retries, 1);
  });

  group('trial status', () {
    OrganizerBillState withTrial(HostTrialStatus? trial) => OrganizerBillState(
      currencyCode: 'INR',
      now: organizerNow,
      bills: const [],
      plan: HostPlanStatus.ticketing,
      trial: trial,
    );

    testWidgets('a running trial shows days left and its end, no price', (
      tester,
    ) async {
      await _pump(
        tester,
        withTrial(
          HostTrialStatus(
            state: HostTrialState.active,
            startsAt: DateTime(2026, 10, 20),
            endsAt: DateTime(2026, 11, 19),
            daysLeft: 12,
          ),
        ),
      );
      expect(find.text('Free trial ends on Nov 19, 2026'), findsOneWidget);
      expect(find.text('12 days left'), findsOneWidget);
    });

    testWidgets('an ended trial is neutral status with its date', (
      tester,
    ) async {
      await _pump(
        tester,
        withTrial(
          HostTrialStatus(
            state: HostTrialState.ended,
            startsAt: DateTime(2026, 9),
            endsAt: DateTime(2026, 10),
            daysLeft: null,
          ),
        ),
      );
      expect(find.text('Your free trial ended on Oct 1, 2026'), findsOneWidget);
    });

    testWidgets('before the first event the trial waits for it', (
      tester,
    ) async {
      await _pump(
        tester,
        withTrial(
          const HostTrialStatus(
            state: HostTrialState.notStarted,
            startsAt: null,
            endsAt: null,
            daysLeft: null,
          ),
        ),
      );
      expect(
        find.text('Your free trial starts with your first event'),
        findsOneWidget,
      );
    });

    testWidgets('unknown terms or no status show nothing', (tester) async {
      await _pump(
        tester,
        withTrial(
          const HostTrialStatus(
            state: HostTrialState.unconfigured,
            startsAt: null,
            endsAt: null,
            daysLeft: null,
          ),
        ),
      );
      expect(find.textContaining('Free trial'), findsNothing);
      await _pump(tester, withTrial(null));
      expect(find.textContaining('Free trial'), findsNothing);
    });
  });

  group("the bill's sales divide by the currency's own minor unit", () {
    Future<void> pumpBill(WidgetTester tester, String currency) => _pump(
      tester,
      OrganizerBillState(
        currencyCode: currency,
        now: organizerNow,
        bills: [organizerBill()],
      ),
    );

    testWidgets('rupees in English still group the Indian way', (tester) async {
      await pumpBill(tester, 'INR');
      expect(
        find.textContaining('On ₹1,48,000 in sales and memberships'),
        findsOne,
      );
    });

    testWidgets('dollars are hundredths', (tester) async {
      await pumpBill(tester, 'USD');
      expect(
        find.textContaining('On \$148,000 in sales and memberships'),
        findsOne,
      );
    });

    testWidgets('yen have no minor unit', (tester) async {
      await pumpBill(tester, 'JPY');
      expect(
        find.textContaining('On ¥14,800,000 in sales and memberships'),
        findsOne,
      );
    });
  });
}
