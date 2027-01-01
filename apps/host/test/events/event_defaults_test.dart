import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a save the phone could not confirm waits above the defaults '
      'with Retry, and nothing else changes until it goes through', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final saved = <ManagerEventSetupPreferences>[];
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: CatchScreen(
            body: HostEventDefaultsBody(
              state: const HostEventDefaultsState(
                status: HostEventDefaultsStatus.ready,
                preferences: ManagerEventSetupPreferences(
                  refundPolicy: 'flexible',
                ),
              ),
              onChange: saved.add,
              onRetryUpdate: () => retries++,
              onRetry: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text('We’re not sure your last change was saved'),
      findsOneWidget,
    );
    await tester.tap(find.text('No refunds'));
    expect(saved, isEmpty);
    await tester.tap(find.text('Save it again'));
    expect(retries, 1);
  });

  group('the starting price', () {
    testWidgets('is in the market currency when the defaults name none', (
      tester,
    ) async {
      final saved = await _pumpPrice(
        tester,
        marketCurrency: 'NPR',
        preferences: const ManagerEventSetupPreferences(
          startingPriceMinor: 50000,
        ),
      );
      expect(find.text('${_symbol('NPR')}500'), findsOneWidget);
      expect(_symbol('NPR'), isNot(_symbol('INR')));

      _price(tester).onChanged!(550);
      expect(saved.single.startingPriceMinor, 55000);
      // Only the price changes: the market currency is not saved for them.
      expect(saved.single.currency, isNull);
    });

    testWidgets('is in rupees for an organizer in India', (tester) async {
      await _pumpPrice(
        tester,
        marketCurrency: 'INR',
        preferences: const ManagerEventSetupPreferences(
          startingPriceMinor: 50000,
        ),
      );
      expect(find.text('${_symbol('INR')}500'), findsOneWidget);
    });

    testWidgets('keeps its paise, also when it is stepped', (tester) async {
      final saved = await _pumpPrice(
        tester,
        marketCurrency: 'INR',
        preferences: const ManagerEventSetupPreferences(
          startingPriceMinor: 149950,
        ),
      );
      expect(find.text('₹1,499.50'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Raise the starting price'));
      await tester.pump();
      expect(saved.single.startingPriceMinor, 154950);
    });

    testWidgets('is in the saved currency, by its own exponent, over the '
        'market', (tester) async {
      final saved = await _pumpPrice(
        tester,
        marketCurrency: 'NPR',
        preferences: const ManagerEventSetupPreferences(
          currency: 'JPY',
          startingPriceMinor: 500,
        ),
      );
      expect(find.text('${_symbol('JPY')}500'), findsOneWidget);

      _price(tester).onChanged!(550);
      expect(saved.single.startingPriceMinor, 550);
      expect(saved.single.currency, 'JPY');
    });
  });
}

Future<List<ManagerEventSetupPreferences>> _pumpPrice(
  WidgetTester tester, {
  required String marketCurrency,
  required ManagerEventSetupPreferences preferences,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final saved = <ManagerEventSetupPreferences>[];
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: CatchScreen(
          body: HostEventDefaultsBody(
            state: HostEventDefaultsState(
              status: HostEventDefaultsStatus.ready,
              preferences: preferences,
            ),
            marketCurrency: marketCurrency,
            onChange: saved.add,
            onRetry: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return saved;
}

CatchStepper _price(WidgetTester tester) => tester.widget<CatchStepper>(
  find.byKey(const ValueKey<String>('host-event-defaults-price')),
);

/// The sign the body shows for [currency], from the market data.
String _symbol(String currency) => currencyDefinitionForCode(currency).symbol;
