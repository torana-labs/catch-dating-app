import 'package:catch_consumer_app/home/your_plans_body.dart';
import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime(2026, 7, 8, 12);

Future<void> _pump(
  WidgetTester tester,
  List<GuestEventCard> saved, {
  List<GuestEventCard> signedUp = const <GuestEventCard>[],
  VoidCallback? onAllSaved,
  VoidCallback? onExplore,
  VoidCallback? onRetryNightsOut,
  DateTime? selectedDay,
  ValueChanged<DateTime>? onSelectDay,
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
              signedUp: signedUp,
              savedCards: saved,
              attended: null,
              attendedFailed: onRetryNightsOut != null,
              now: _now,
            ),
            onSelectDay: onSelectDay ?? (_) {},
            onOpenEvent: (_) {},
            onAllSaved: onAllSaved ?? () {},
            onExplore: onExplore ?? () {},
            selectedDay: selectedDay,
            onRetryNightsOut: onRetryNightsOut,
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
    await _pump(
      tester,
      const <GuestEventCard>[],
      signedUp: guestEventCardsOf([
        buildEvent(id: 'run', startTime: _now.add(const Duration(days: 1))),
      ]),
    );
    expect(find.text('All saved'), findsNothing);
    final saved = find.byKey(const ValueKey('your-plans-saved'));
    expect(
      find.descendant(of: saved, matching: find.text('Nothing saved yet')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: saved, matching: find.text('See events')),
      findsOneWidget,
    );
  });

  testWidgets('a day with nothing on it says so once, and shows all', (
    tester,
  ) async {
    final picked = <DateTime>[];
    final day = DateTime(_now.year, _now.month, _now.day + 3);
    await _pump(
      tester,
      guestEventCardsOf([
        buildEvent(id: 'saved', startTime: _now.add(const Duration(days: 2))),
      ]),
      signedUp: guestEventCardsOf([
        buildEvent(id: 'run', startTime: _now.add(const Duration(days: 1))),
      ]),
      selectedDay: day,
      onSelectDay: picked.add,
    );
    expect(find.text('Nothing booked that day'), findsOneWidget);
    expect(find.byKey(const ValueKey('your-plans-saved')), findsNothing);
    await tester.tap(find.text('Show all'));
    expect(picked, [day]);
  });

  testWidgets('a failed read of nights out is not the same as none', (
    tester,
  ) async {
    var retried = 0;
    await _pump(
      tester,
      const <GuestEventCard>[],
      signedUp: guestEventCardsOf([
        buildEvent(id: 'run', startTime: _now.add(const Duration(days: 1))),
      ]),
      onRetryNightsOut: () => retried++,
    );
    expect(find.text('We couldn’t load past events'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('no plans at all is one empty state that opens Explore', (
    tester,
  ) async {
    var explored = 0;
    await _pump(tester, const <GuestEventCard>[], onExplore: () => explored++);
    expect(find.text('Nothing planned yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('your-plans-days')), findsNothing);
    expect(find.byKey(const ValueKey('your-plans-booked')), findsNothing);
    expect(find.byKey(const ValueKey('your-plans-saved')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('your-plans-explore')));
    expect(explored, 1);
  });
}
