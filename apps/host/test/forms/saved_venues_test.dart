import 'dart:async';

import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/create/create_live_screen_support.dart';

final _l10n = AppLocalizationsEn();
const _choose = ValueKey<String>('create-saved-places');
const _save = ValueKey<String>('create-save-place');
const _place = ValueKey<String>('create-place');

OrganizerEventVenue _venue(String id, String name, {double latitude = 19.05}) =>
    OrganizerEventVenue(
      organizerId: 'organizer-1',
      venueId: id,
      label: name,
      meetingLocation: EventMeetingLocation(
        name: name,
        address: '$name Road, Mumbai',
        placeId: 'place-$id',
        latitude: latitude,
        longitude: 72.83,
      ),
      defaultEventCapacity: 40,
      status: OrganizerEventVenueStatus.active,
    );

/// A draft that already has a place from the map.
EventDraft _placed(EventDraft draft) => draft.copyWith(
  meetingPoint: 'Copper Kettle Hall',
  meetingLocationAddress: '4 Mill Lane, Mumbai',
  meetingLocationPlaceId: 'place-copper',
  startingPointLat: 19.1,
  startingPointLng: 72.9,
);

void main() {
  setUpAll(loadCatchTestFonts);

  /// Opens the flow and moves on to When and where.
  Future<void> open(
    WidgetTester tester,
    CreateScreenHarness app, {
    double width = 390,
    double textScale = 1,
    EventDraft Function(EventDraft)? draft,
  }) async {
    await app.pump(tester, width: width, textScale: textScale, draft: draft);
    await tester.tap(find.text(_l10n.hostCreateNext));
    await pumpFeatureUi(tester);
    expect(find.byKey(_place), findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await pumpFeatureUi(tester);
  }

  Finder venueRow(String id) => find.byKey(ValueKey<String>('saved-place-$id'));
  Finder venueRemove(String id) =>
      find.byKey(ValueKey<String>('saved-place-remove-$id'));

  testWidgets('no saved places shows no row, and no place nothing to save', (
    tester,
  ) async {
    await open(tester, CreateScreenHarness());
    expect(find.byKey(_choose), findsNothing);
    expect(find.byKey(_save), findsNothing);
  });

  testWidgets('choosing a saved place fills it in and sends it with Next', (
    tester,
  ) async {
    final app = CreateScreenHarness(
      venues: FakeVenues([
        _venue('one', 'Blue Lantern Hall'),
        _venue('two', 'Riverside Court', latitude: 19.2),
      ]),
    );
    await open(tester, app);
    await tap(tester, find.byKey(_choose));
    expect(find.text('Blue Lantern Hall Road, Mumbai'), findsOneWidget);
    await tap(tester, venueRow('two'));

    expect(find.byType(CatchSheet), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(_place),
        matching: find.textContaining('Riverside Court'),
      ),
      findsOneWidget,
    );
    // It is saved already, so there is nothing to offer.
    expect(find.byKey(_save), findsNothing);

    await tap(tester, find.text(_l10n.hostCreateNext));
    final sent = app.server.sent.last.details.meetingLocation!;
    expect(sent.name, 'Riverside Court');
    expect(sent.address, 'Riverside Court Road, Mumbai');
    expect(sent.placeId, 'place-two');
    expect(sent.latitude, 19.2);
  });

  testWidgets('a new place is saved once and then says so', (tester) async {
    final app = CreateScreenHarness();
    await open(tester, app, draft: _placed);
    final gate = app.venues.gate = Completer<void>();
    await tester.tap(find.byKey(_save));
    await tester.pump();
    await tester.tap(find.byKey(_save));
    await tester.pump();
    gate.complete();
    await pumpFeatureUi(tester);

    final saved = app.venues.saved.single;
    expect(saved.label, 'Copper Kettle Hall');
    expect(saved.meetingLocation.address, '4 Mill Lane, Mumbai');
    expect(saved.meetingLocation.placeId, 'place-copper');
    expect(saved.status, OrganizerEventVenueStatus.active);
    expect(
      find.descendant(of: find.byKey(_save), matching: find.text('Saved')),
      findsOneWidget,
    );
    expect(find.byKey(_choose), findsOneWidget);
  });

  testWidgets('a name longer than the server takes is shortened', (
    tester,
  ) async {
    final app = CreateScreenHarness();
    await open(
      tester,
      app,
      draft: (draft) => _placed(draft).copyWith(meetingPoint: 'Hall ' * 40),
    );
    await tap(tester, find.byKey(_save));
    expect(app.venues.saved.single.label.length, lessThanOrEqualTo(120));
  });

  for (final (name, error) in [
    ('refuses', StateError('Only organizer managers can save venues.')),
    ('is out of reach', TimeoutException('no answer')),
  ]) {
    testWidgets('when the server $name the place can be saved again', (
      tester,
    ) async {
      final app = CreateScreenHarness();
      await open(tester, app, draft: _placed);
      app.venues.error = error;
      await tap(tester, find.byKey(_save));
      // Why stands over the row that was pressed, and stays there.
      await pumpFeatureUiFor(tester, const Duration(seconds: 20));
      expect(
        find.descendant(of: find.byKey(_save), matching: find.byType(Text)),
        findsNWidgets(2),
      );
      expect(find.text('Save this place for next time'), findsOneWidget);

      app.venues.error = null;
      await tap(tester, find.byKey(_save));
      expect(find.text('Saved'), findsOneWidget);
    });
  }

  testWidgets('leaving while a place saves is safe', (tester) async {
    final app = CreateScreenHarness();
    await open(tester, app, draft: _placed);
    final gate = app.venues.gate = Completer<void>();
    await tester.tap(find.byKey(_save));
    await tester.pump();
    await app.show(tester, const SizedBox.shrink());
    gate.complete();
    await pumpFeatureUi(tester);
    expect(app.venues.saved, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Remove archives a place and keeps the rest of it', (
    tester,
  ) async {
    final app = CreateScreenHarness(
      venues: FakeVenues([
        _venue('one', 'Blue Lantern Hall'),
        _venue('two', 'Riverside Court', latitude: 19.2),
      ]),
    );
    await open(tester, app);
    await tap(tester, find.byKey(_choose));

    expect(venueRemove('one'), findsNothing);
    await tap(tester, find.text(_l10n.hostCreateSavedPlacesEdit));
    app.venues.error = StateError('offline');
    await tap(tester, venueRemove('one'));
    expect(
      tester.widget<CatchSheet>(find.byType(CatchSheet)).error,
      isNotEmpty,
    );
    expect(venueRow('one'), findsOneWidget);

    app.venues.error = null;
    await tap(tester, venueRemove('one'));
    final archived = app.venues.saved.single;
    expect(archived.venueId, 'one');
    expect(archived.status, OrganizerEventVenueStatus.archived);
    expect(archived.label, 'Blue Lantern Hall');
    expect(archived.defaultEventCapacity, 40);
    expect(venueRow('one'), findsNothing);
    expect(venueRow('two'), findsOneWidget);

    // The last one closes the sheet and takes the row with it.
    await tap(tester, venueRemove('two'));
    expect(find.byType(CatchSheet), findsNothing);
    expect(find.byKey(_choose), findsNothing);
  });

  testWidgets('it all fits at 320 with double text', (tester) async {
    final app = CreateScreenHarness(
      venues: FakeVenues([_venue('one', 'The Blue Lantern Community Hall')]),
    );
    await open(tester, app, width: 320, textScale: 2, draft: _placed);
    expect(find.byKey(_save), findsOneWidget);
    await tap(tester, find.byKey(_choose));
    expect(venueRow('one'), findsOneWidget);
    await tap(tester, find.text(_l10n.hostCreateSavedPlacesEdit));
    expect(tester.getSize(venueRemove('one')).width, lessThan(320));
    expect(tester.takeException(), isNull);
  });
}
