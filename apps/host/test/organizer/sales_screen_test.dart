import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/sales_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/empty_host_sales.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

const _month = HostSalesMonth(2026, 11);

class _NoRefunds extends OrganizerRefundsController {
  @override
  Future<OrganizerRefundsState> build(String organizerId) async =>
      const OrganizerRefundsState(refunds: []);
}

void main() {
  testWidgets('failed payments and a failed earlier month say so, and one Try '
      'again reads both', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final reads = <String, int>{};
    T once<T>(String read, T value) {
      final count = reads.update(read, (count) => count + 1, ifAbsent: () => 1);
      return count == 1 ? throw StateError('offline') : value;
    }

    final august = _month.previous.previous.previous;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(organizerOwnerUid)),
          hostOperableOrganizersProvider(
            organizerOwnerUid,
          ).overrideWithValue(AsyncData([lanternLane()])),
          organizerRefundsControllerProvider.overrideWith2((_) => _NoRefunds()),
          hostHasSalesProvider(
            'lantern-lane',
          ).overrideWithValue(const AsyncData(true)),
          hostMembershipSalesProvider(
            organizerId: 'lantern-lane',
            month: _month,
          ).overrideWithValue(const AsyncData([])),
          hostSalesPageProvider(
            organizerId: 'lantern-lane',
            month: _month,
            filter: HostSalesFilter.all,
            limit: HostSalesRepository.pageSize,
          ).overrideWith((ref) async* {
            yield once(
              'payments',
              const HostSalesPage(sales: [], hasMore: false),
            );
          }),
          for (final month in _month.trailing(6))
            hostSalesSummaryProvider(
              organizerId: 'lantern-lane',
              month: month,
            ).overrideWith(
              (ref) async => month == august
                  ? once('august', emptyHostSales(month))
                  : emptyHostSales(month),
            ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HostSalesScreen(organizerId: 'lantern-lane', now: organizerNow),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    final payments = find.byKey(const ValueKey('host-sales-payments-failed'));
    final history = find.byKey(const ValueKey('host-sales-history-failed'));
    expect(payments, findsOneWidget);
    expect(history, findsOneWidget);
    expect(find.text('Payments'), findsOneWidget);
    expect(find.text('No sales in November 2026'), findsNothing);
    expect(find.text('Nothing sold yet'), findsNothing);

    await tester.tap(
      find.descendant(of: payments, matching: find.text('Try again')),
    );
    await pumpFeatureUi(tester);
    expect(payments, findsNothing);
    expect(history, findsNothing);
    expect(find.text('No sales in November 2026'), findsOneWidget);
    expect(reads, {'payments': 2, 'august': 2});
  });
}
