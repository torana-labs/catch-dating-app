import 'dart:convert';

import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_detail_body.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The two public pages drawn from the records the website's tests read. Each
/// fact has one place on the page: a name, date, place or price that shows
/// twice fails here.
void main() {
  final now = DateTime.utc(2026, 5, 15, 6);

  Map<String, dynamic> record(String name) =>
      jsonDecode(
            repoFile('contracts/fixtures/valid/$name.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  Future<void> pump(WidgetTester tester, Widget body) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 6000);
    addTearDown(tester.view.reset);
    await pumpEventsTestApp(tester, CatchRoot(child: CatchScreen(body: body)));
    await tester.pump();
  }

  /// How many pieces of text on the page contain [fact].
  int times(WidgetTester tester, String fact) =>
      find.textContaining(fact, findRichText: true).evaluate().length;

  testWidgets('the event page says each fact once', (tester) async {
    final page = EventPage.fromPage(record('event_public_page_doc'));
    final state = eventPageStateFrom(
      page: page,
      event: null,
      l10n: AppLocalizationsEn(),
      now: now,
    );
    await pump(
      tester,
      EventDetailBody(
        state: state,
        enableMapNetworkTiles: false,
        onOpenOrganizer: () {},
        onOpenMap: () {},
        onOpenEvent: (_) {},
        onOpenCompanion: () {},
        onInvite: (_) {},
        onAddToCalendar: (_) {},
      ),
    );

    for (final fact in [state.title, state.when.value]) {
      expect(times(tester, fact), 1, reason: fact);
    }
    // Other events' rows carry their own places and prices.
    final sharedPlace = state.more
        .where((other) => other.event.place == state.where.value)
        .length;
    expect(times(tester, state.where.value), 1 + sharedPlace);
    expect(find.text(state.price.label), findsNWidgets(1 + state.more.length));
  });

  testWidgets('the organizer page says each fact once', (tester) async {
    final page = OrganizerPage.fromPage(record('organizer_public_page_doc'));
    final state = OrganizerDetailBodyState.fromPage(
      page: page,
      isAuthenticated: true,
      now: now,
    );
    await pump(tester, OrganizerDetailBody(state: state, now: now));

    expect(find.text(page.name), findsOneWidget);
    expect(times(tester, '@${page.instagramHandle}'), 1);
    expect(times(tester, '4.5'), 1);
    final next = state.nextEvent!;
    expect(times(tester, next.title), 1);
    final start = next.localStartTime;
    final day = '${EventFormatters.shortWeekday(start)} ${start.day}';
    expect(times(tester, day), 1, reason: day);
    for (final event in state.laterEvents) {
      expect(find.text(event.title), findsOneWidget, reason: event.title);
    }
  });
}
