import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/events.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/event_request_fixtures.dart';
import '../support/events/events_fixtures.dart';

/// Requests to join are sorted in the team's piles on Guests, and answered
/// together; several waiting guests are offered places together.
void main() {
  setUpAll(loadCatchTestFonts);
  late FakeEventRepository events;
  setUp(() => events = FakeEventRepository());

  Future<void> open(
    WidgetTester tester, {
    required HostEventGuestList list,
    Map<String, RequestGuest> asked = const {},
    Map<String, String> waitlist = const {},
    int capacity = 20,
  }) async {
    tester.view.physicalSize = const Size(393, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...requestOverrides(
            asked: asked,
            waitlist: waitlist,
            capacity: capacity,
          ),
          eventRepositoryProvider.overrideWithValue(events),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HostEventManageRouteScreen(
            organizerId: requestsEvent.organizerId,
            eventId: requestsEvent.eventId,
            initialSection: HostEventManageSection.guests,
            referenceNow: eventsNow,
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(CatchMetricPicker<HostEventGuestList>),
        matching: find.text(
          list == HostEventGuestList.asked ? 'Asked' : 'Waitlist',
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  final several = <String, RequestGuest>{
    'u-tara': (name: 'Tara Menon', pile: null),
    'u-dev': (name: 'Dev Pillai', pile: null),
    'u-meera': (name: 'Meera Joshi', pile: EventRequestPile.letIn),
    'u-rohan': (name: 'Rohan Das', pile: EventRequestPile.notNow),
  };

  testWidgets('a pile moves someone and tells nobody', (tester) async {
    await open(tester, list: HostEventGuestList.asked, asked: several);
    expect(find.text('Meera Joshi'), findsNothing);
    expect(find.text('15 of 20 places'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('host-sort-a-u-tara-letIn')),
    );
    await pumpFeatureUi(tester);
    expect(events.sortedRequests, [
      {'u-tara': EventRequestPile.letIn},
    ]);
    expect(find.text('16 of 20 places'), findsOneWidget);
    expect(find.text('Tara Menon'), findsNothing);
    expect(events.answeredRequests, isEmpty);
    expect(events.decidedJoinRequestUserId, isNull);
  });

  testWidgets('several picked move together', (tester) async {
    await open(tester, list: HostEventGuestList.asked, asked: several);
    await tester.tap(find.text('Pick several'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Pick all'));
    await pumpFeatureUi(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('host-sort-dock-notNow')),
    );
    await pumpFeatureUi(tester);
    expect(events.sortedRequests, [
      {'u-tara': EventRequestPile.notNow, 'u-dev': EventRequestPile.notNow},
    ]);
    expect(find.text('Everyone is sorted'), findsOneWidget);
  });

  testWidgets('Review and send answers the piles, and says who is left', (
    tester,
  ) async {
    events.answerOutcomes['u-meera'] = EventRequestAnswerOutcome.full;
    await open(tester, list: HostEventGuestList.asked, asked: several);
    await tester.tap(find.byKey(const ValueKey<String>('host-sort-review')));
    await pumpFeatureUi(tester);
    expect(
      find.textContaining('They have a place, and hear now.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('host-answer-send')));
    await pumpFeatureUi(tester);
    expect(events.answeredRequests, [
      {'u-meera': EventRequestPile.letIn, 'u-rohan': EventRequestPile.notNow},
    ]);
    expect(find.text('1 person was left out'), findsOneWidget);
    expect(find.textContaining('There is no place left'), findsOneWidget);
  });

  testWidgets('chosen waiting guests are offered places together', (
    tester,
  ) async {
    await open(
      tester,
      list: HostEventGuestList.waitlist,
      asked: several,
      waitlist: {
        'u-anil': 'Anil Kapoor Rao',
        'u-bina': 'Bina Seth',
        'u-chet': 'Chetan Gill',
      },
      capacity: 16,
    );
    // Those who asked wait for an answer, not for a place.
    expect(find.text('Tara Menon'), findsNothing);
    await tester.tap(find.text('Pick several'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Pick all'));
    await pumpFeatureUi(tester);
    final offer = find.byKey(
      const ValueKey<String>('host-guests-offer-picked'),
    );
    expect(tester.widget<CatchButton>(offer).onPressed, isNull);
    await tester.tap(find.text('Bina Seth'));
    await pumpFeatureUi(tester);
    await tester.tap(offer);
    await pumpFeatureUi(tester);
    expect(events.createdWaitlistOfferUserIds, ['u-anil', 'u-chet']);
  });

  test('the pile comes from the guest row', () async {
    final container = ProviderContainer.test(
      overrides: requestOverrides(asked: several),
    );
    final provider = hostEventGuestsControllerProvider(requestsEvent);
    container.listen(provider, (_, _) {});
    await flushTestEventQueue();
    final state = container.read(provider);
    expect(state.toSend, 2);
    expect(state.tally.everyone.coming, 15);
    expect(state.tally.places, 20);
  });

  test('a pile this build does not know reads as still to sort', () {
    final row = eventsAttendee('a-1', 'Asha Rao').copyWith(linkedUid: 'u-1');
    expect(
      EventAttendee.fromJson({
        ...row.toJson(),
        'id': 'a-1',
        'requestPile': 'later',
      }).requestPile,
      isNull,
    );
  });
}
