import 'package:catch_consumer_app/home/your_plans_body.dart';
import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime(2026, 7, 8, 12);

Future<void> _pump(
  WidgetTester tester,
  List<GuestEventCard> saved, {
  VoidCallback? onAllSaved,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: YourPlansBody(
            state: buildYourPlansState(
              signedUp: const <GuestEventCard>[],
              savedCards: saved,
              attended: null,
              now: _now,
            ),
            onSelectDay: (_) {},
            onOpenEvent: (_) {},
            onAllSaved: onAllSaved ?? () {},
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('All saved is the Saved section header link', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      guestEventCardsOf([
        buildEvent(id: 'saved', startTime: _now.add(const Duration(days: 2))),
      ]),
      onAllSaved: () => opened++,
    );
    final section = find.byKey(const ValueKey('your-plans-saved'));
    final link = find.descendant(of: section, matching: find.text('All saved'));
    expect(link, findsOneWidget);
    // It sits on the section title's line, above the rows.
    final title = tester.getRect(
      find.descendant(of: section, matching: find.text('Saved, not booked')),
    );
    expect(tester.getCenter(link).dy, closeTo(title.center.dy, title.height));
    await tester.tap(link);
    expect(opened, 1);
  });

  testWidgets('nothing saved, no All saved link', (tester) async {
    await _pump(tester, const <GuestEventCard>[]);
    expect(find.text('All saved'), findsNothing);
    expect(find.text('Save events on Explore to keep them here'), findsOne);
  });
}
