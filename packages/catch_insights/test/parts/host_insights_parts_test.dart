import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_insights/parts/host_analytics_source_meter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: CatchScreen(body: CatchPageBody(child: child)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('a metric tile writes exact money, ratings, dashes and a '
      'caller note', (tester) async {
    await _pump(
      tester,
      const CatchStack(
        children: [
          HostAnalyticsMetricTile(
            label: 'Ticket sales',
            value: 1297400,
            currencyCode: 'INR',
            figure: HostAnalyticsFigure.moneyExact,
            previousValue: 1000000,
            note: 'from 24 payments',
          ),
          HostAnalyticsMetricTile(
            label: 'Bookings',
            value: 14800000,
            currencyCode: 'INR',
          ),
          HostAnalyticsMetricTile(
            label: 'Refunds',
            value: 148000,
            currencyCode: 'INR',
          ),
          HostAnalyticsMetricTile(
            label: 'Rating',
            value: 4.75,
            figure: HostAnalyticsFigure.rating,
          ),
          HostAnalyticsMetricTile(label: 'New faces', value: null),
        ],
      ),
    );

    expect(find.text('₹12,974'), findsOneWidget);
    expect(find.text('₹1.48L'), findsOneWidget);
    expect(find.text('₹1,480'), findsOneWidget);
    expect(find.text('from 24 payments'), findsOneWidget);
    expect(find.textContaining('Up'), findsNothing);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('a metric tile reads money by its currency, not as rupees', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchStack(
        children: [
          HostAnalyticsMetricTile(
            label: 'Ticket sales',
            value: 14800000,
            currencyCode: 'NPR',
          ),
          HostAnalyticsMetricTile(
            label: 'Bookings',
            value: 12974,
            currencyCode: 'JPY',
            figure: HostAnalyticsFigure.moneyExact,
          ),
        ],
      ),
    );

    // Nepal rupees keep the reader's grouping; yen have no minor unit.
    expect(find.text('Rs148K'), findsOneWidget);
    expect(find.text('¥12,974'), findsOneWidget);
    expect(find.textContaining('L'), findsNothing);
  });

  testWidgets('a night row names the month in a long period', (tester) async {
    for (final (showMonth, day) in [(false, 'Wed'), (true, 'Oct')]) {
      await _pump(
        tester,
        HostAnalyticsNightRow(
          showMonth: showMonth,
          night: HostAnalyticsNight(
            eventId: 'full',
            title: 'Long Table Supper',
            startTime: DateTime(2026, 10, 21, 20),
            booked: 14,
          ),
        ),
      );
      expect(find.text(day), findsOneWidget);
      expect(find.text('21'), findsOneWidget);
    }
  });

  testWidgets('a night row says Full, or its fill', (tester) async {
    await _pump(
      tester,
      CatchStack(
        children: [
          HostAnalyticsNightRow(
            night: HostAnalyticsNight(
              eventId: 'full',
              title: 'Long Table Supper',
              startTime: DateTime(2026, 10, 21, 20),
              booked: 14,
              capacity: 14,
              rating: 4.9,
            ),
          ),
          HostAnalyticsNightRow(
            night: HostAnalyticsNight(
              eventId: 'open',
              title: 'Open Mic',
              startTime: DateTime(2026, 10, 22, 20),
              booked: 9,
            ),
          ),
        ],
      ),
    );

    final full = tester.widget<CatchEventRow>(
      find.widgetWithText(CatchEventRow, 'Long Table Supper'),
    );
    expect(full.status, 'Full');
    expect(full.support, '14 of 14 · rated 4.9');
    expect(full.date.day, 'Wed');
    final open = tester.widget<CatchEventRow>(
      find.widgetWithText(CatchEventRow, 'Open Mic'),
    );
    expect(open.status, isNull);
    expect(open.meter, isNull);
    expect(open.support, '9 booked');
  });

  testWidgets('the source meter keeps three sources and folds the rest into '
      'Other', (tester) async {
    await _pump(
      tester,
      const HostAnalyticsSourceMeter(
        label: 'Where visitors came from',
        shares: [
          HostAnalyticsSourceShare(source: 'qr', count: 4),
          HostAnalyticsSourceShare(source: 'instagram', count: 61),
          HostAnalyticsSourceShare(source: 'other', count: 2),
          HostAnalyticsSourceShare(source: 'whatsapp', count: 22),
          HostAnalyticsSourceShare(source: 'direct', count: 11),
        ],
      ),
    );

    final meter = tester.widget<CatchMeter>(find.byType(CatchMeter));
    expect(meter.variant, CatchMeterVariant.stack);
    expect(meter.parts.map((part) => part.label), [
      'Instagram',
      'WhatsApp',
      'Direct visits',
      'Other places',
    ]);
    expect(meter.parts.last.value, 6);
    expect(meter.parts.last.color, CatchMeterPartColor.muted);
  });
}
