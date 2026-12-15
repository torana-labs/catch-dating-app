import 'package:catch_dating_app/pages/event/widgets/event_book_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<bool?> _openSheet(
  WidgetTester tester, {
  String? price,
  String? placesNote,
  String? phoneNumber,
}) async {
  bool? result;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Center(
          child: CatchButton(
            label: 'Book',
            onPressed: () async => result = await showEventBookSheet(
              context,
              event: buildEvent(name: 'Sunrise social run'),
              price: price,
              placesNote: placesNote,
              phoneNumber: phoneNumber,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Book'));
  await pumpFeatureUi(tester);
  return result;
}

void main() {
  testWidgets('a free place books without a price', (tester) async {
    await _openSheet(tester);

    expect(find.text('Book Sunrise social run'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Your number'), findsNothing);

    await tester.tap(find.byKey(EventBookSheetKeys.confirm));
    await pumpFeatureUi(tester);
    expect(find.text('Book Sunrise social run'), findsNothing);
  });

  testWidgets('a paid place shows its price, places and the guest number', (
    tester,
  ) async {
    await _openSheet(
      tester,
      price: '₹499',
      placesNote: '2 places left',
      phoneNumber: '+91 98200 00000',
    );

    expect(find.text('Pay ₹499'), findsOneWidget);
    expect(find.text('2 places left'), findsOneWidget);
    expect(find.text('+91 98200 00000'), findsOneWidget);
  });

  testWidgets('closing the sheet does not book', (tester) async {
    var confirmed = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Center(
            child: CatchButton(
              label: 'Book',
              onPressed: () async => confirmed = await showEventBookSheet(
                context,
                event: buildEvent(name: 'Sunrise social run'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Book'));
    await pumpFeatureUi(tester);
    Navigator.of(tester.element(find.text('Book Sunrise social run'))).pop();
    await pumpFeatureUi(tester);

    expect(confirmed, isFalse);
  });
}
