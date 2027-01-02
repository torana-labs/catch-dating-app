import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/field_currency.dart';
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
    await tester.tap(find.text('Up to 3 days before'));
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
      expect(_shown('NPR', '500'), findsOneWidget);
      expect(_symbol('NPR'), isNot(_symbol('INR')));

      await _type(tester, '550');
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
      expect(_shown('INR', '500'), findsOneWidget);
    });

    testWidgets('keeps its paise and saves once, when its box is left', (
      tester,
    ) async {
      final saved = await _pumpPrice(
        tester,
        marketCurrency: 'INR',
        preferences: const ManagerEventSetupPreferences(
          startingPriceMinor: 149950,
        ),
      );
      expect(_shown('INR', '1,499.50'), findsOneWidget);
      await tester.enterText(_box, '1549.5');
      await tester.pump();
      expect(saved, isEmpty);
      await _leave(tester);
      expect(saved.single.startingPriceMinor, 154950);
    });

    testWidgets('can be taken away, and one over the highest says so instead '
        'of saving', (tester) async {
      final saved = await _pumpPrice(
        tester,
        marketCurrency: 'INR',
        preferences: const ManagerEventSetupPreferences(
          startingPriceMinor: 50000,
        ),
      );
      await _type(tester, '1000001');
      expect(saved, isEmpty);
      expect(find.text('Enter ₹10,00,000 or less'), findsOneWidget);
      await _type(tester, '');
      expect(saved.single.startingPriceMinor, isNull);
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
      expect(_shown('JPY', '500'), findsOneWidget);

      await _type(tester, '550');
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

final _box = find.descendant(
  of: find.byKey(const ValueKey<String>('host-event-defaults-price')),
  matching: find.byType(TextField),
);

/// The price's box holding [amount] after the sign of [currency].
Finder _shown(String currency, String amount) => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      widget.controller?.text == amount &&
      widget.decoration?.prefixText == _symbol(currency),
);

Future<void> _leave(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

Future<void> _type(WidgetTester tester, String price) async {
  await tester.enterText(_box, price);
  await _leave(tester);
}

/// The sign the price's box shows for [currency], from the market data.
String _symbol(String currency) => fieldCurrency(currency).symbol;
