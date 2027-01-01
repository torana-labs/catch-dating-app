import 'dart:async';

import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_pages/event_map/event_location_map_screen.dart';
import 'package:catch_pages/event_map/event_location_map_state.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  group('Events widgets', () {
    testWidgets('basic input widgets render their states and handle taps', (
      tester,
    ) async {
      var pickerTapped = false;
      var decreased = false;
      var increased = false;

      await pumpEventsTestApp(
        tester,
        Scaffold(
          body: Column(
            children: [
              CatchFieldLabelText(
                copy: catchFieldLabelTextCopy(AppLocalizationsEn()),
                label: 'Distance',
                size: CatchFieldLabelTextSize.lg,
              ),
              _TestPickerTile(
                icon: CatchIcons.date,
                value: null,
                placeholder: 'Select a date',
                onTap: () => pickerTapped = true,
              ),
              _TestPickerTile(
                icon: CatchIcons.time,
                value: '23/04/2026',
                placeholder: 'Unused',
                onTap: () {},
              ),
              CatchStepper(
                value: 75,
                onChanged: (minutes) =>
                    minutes < 75 ? decreased = true : increased = true,
                decreaseSemanticLabel: 'Decrease duration',
                increaseSemanticLabel: 'Increase duration',
                valueLabelBuilder: (minutes) => '${minutes.round()} min',
              ),
            ],
          ),
        ),
      );

      expect(find.text('Distance'), findsOneWidget);
      expect(find.text('Select a date'), findsOneWidget);
      expect(find.text('23/04/2026'), findsOneWidget);
      expect(find.text('75 min'), findsOneWidget);
      expect(
        tester
            .getSize(find.widgetWithText(CatchControlSurface, 'Select a date'))
            .height,
        CatchControlMetrics.mdMinHeight,
      );
      expect(
        tester.getSize(find.widgetWithText(CatchStepper, '75 min')).height,
        CatchStepperRepeatButton.hitExtent,
      );

      await tester.tap(find.text('Select a date'));
      await tester.tap(findByTooltip('Decrease duration'));
      await tester.tap(findByTooltip('Increase duration'));
      await tester.pump();

      expect(pickerTapped, isTrue);
      expect(decreased, isTrue);
      expect(increased, isTrue);
    });

    testWidgets('event location map centers a pinned event and labels it', (
      tester,
    ) async {
      final event = buildEvent(
        meetingPoint: 'Race Course Road main gate',
        locationDetails: 'Look for the Catch demo pacer near the entrance.',
        startingPointLat: 22.7196,
        startingPointLng: 75.8577,
      );

      await pumpEventsTestApp(
        tester,
        EventLocationMapScreen(
          state: EventLocationMapState.fromEvent(
            event,
            enableNetworkTiles: false,
          ),
          onGetDirections: () {},
        ),
      );

      expect(find.text('Event location'), findsNothing);
      // The card names the place once; its pin is a bare dot.
      expect(find.byType(CatchMapMarker), findsOneWidget);
      expect(find.text('Race Course Road main gate'), findsOneWidget);
      // The same card Explore's map floats over its pins.
      expect(
        tester.widget<CatchSheet>(find.byType(CatchSheet)).overMap,
        isTrue,
      );
      expect(
        find.text('Look for the Catch demo pacer near the entrance.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'event location route shows map-shaped skeleton while loading',
      (tester) async {
        await pumpEventsTestApp(
          tester,
          const EventLocationMapRouteScreen(
            eventId: 'loading-event',
            enableNetworkTiles: false,
          ),
          overrides: [
            eventDetailViewModelProvider(
              'loading-event',
            ).overrideWithValue(const AsyncLoading<EventDetailViewModel?>()),
          ],
        );

        expect(find.byType(CatchScreen), findsOneWidget);
        expect(find.byType(EventLocationMapLoadingBody), findsOneWidget);
        expect(
          tester.widget<CatchSheet>(find.byType(CatchSheet)).overMap,
          isTrue,
        );
        expect(find.byType(CatchSkeleton), findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(findByTooltip('Back'), findsOneWidget);
        // The card keeps its shape, and says nothing until it is read.
        expect(find.bySemanticsLabel('Get directions'), findsNothing);
      },
    );

    testWidgets('event location map keeps directions as an explicit action', (
      tester,
    ) async {
      var openedDirections = false;
      final event = buildEvent(
        meetingPoint: 'Race Course Road main gate',
        startingPointLat: 22.7196,
        startingPointLng: 75.8577,
      );

      await pumpEventsTestApp(
        tester,
        EventLocationMapScreen(
          state: EventLocationMapState.fromEvent(
            event,
            enableNetworkTiles: false,
          ),
          onGetDirections: () => openedDirections = true,
        ),
      );

      await tester.tap(find.text('Get directions'));
      await tester.pump();

      expect(openedDirections, isTrue);
    });

    testWidgets('event location route opens directions externally', (
      tester,
    ) async {
      Uri? openedUri;
      LaunchMode? openedMode;
      final event = buildEvent(
        id: 'directions-event',
        meetingPoint: 'Race Course Road main gate',
        startingPointLat: 22.7196,
        startingPointLng: 75.8577,
      );

      await pumpEventsTestApp(
        tester,
        EventLocationMapRouteScreen(
          eventId: event.id,
          enableNetworkTiles: false,
        ),
        overrides: [
          eventDetailViewModelProvider(event.id).overrideWithValue(
            AsyncData<EventDetailViewModel?>(
              EventDetailViewModel(
                page: buildEventPage(event),
                event: event,
                userProfile: null,
                reviews: const [],
                isAuthenticated: false,
                isHost: false,
                isSaved: false,
                participation: null,
              ),
            ),
          ),
          externalUrlLauncherProvider.overrideWithValue((
            uri, {
            mode = LaunchMode.platformDefault,
          }) async {
            openedUri = uri;
            openedMode = mode;
            return true;
          }),
        ],
      );

      await tester.tap(find.text('Get directions'));
      await tester.pump();

      expect(openedMode, LaunchMode.externalApplication);
      expect(
        openedUri.toString(),
        'https://www.google.com/maps/dir/?api=1&destination=22.7196%2C75.8577&travelmode=walking',
      );
    });

    testWidgets('event location route reports a false directions result', (
      tester,
    ) async {
      final event = buildEvent(
        id: 'directions-false',
        meetingPoint: 'Race Course Road main gate',
        startingPointLat: 22.7196,
        startingPointLng: 75.8577,
      );

      await pumpEventsTestApp(
        tester,
        EventLocationMapRouteScreen(
          eventId: event.id,
          enableNetworkTiles: false,
        ),
        overrides: [
          eventDetailViewModelProvider(event.id).overrideWithValue(
            AsyncData<EventDetailViewModel?>(
              EventDetailViewModel(
                page: buildEventPage(event),
                event: event,
                userProfile: null,
                reviews: const [],
                isAuthenticated: false,
                isHost: false,
                isSaved: false,
                participation: null,
              ),
            ),
          ),
          externalUrlLauncherProvider.overrideWithValue(
            (uri, {mode = LaunchMode.platformDefault}) async => false,
          ),
        ],
      );

      await tester.tap(find.text('Get directions'));
      await tester.pump();

      expect(find.text('Directions didn’t open. Try again.'), findsOneWidget);
    });

    testWidgets(
      'event location route guards duplicate directions taps while pending',
      (tester) async {
        final launchResult = Completer<bool>();
        var launchCallCount = 0;
        final event = buildEvent(
          id: 'directions-pending',
          meetingPoint: 'Race Course Road main gate',
          startingPointLat: 22.7196,
          startingPointLng: 75.8577,
        );

        await pumpEventsTestApp(
          tester,
          EventLocationMapRouteScreen(
            eventId: event.id,
            enableNetworkTiles: false,
          ),
          overrides: [
            eventDetailViewModelProvider(event.id).overrideWithValue(
              AsyncData<EventDetailViewModel?>(
                EventDetailViewModel(
                  page: buildEventPage(event),
                  event: event,
                  userProfile: null,
                  reviews: const [],
                  isAuthenticated: false,
                  isHost: false,
                  isSaved: false,
                  participation: null,
                ),
              ),
            ),
            externalUrlLauncherProvider.overrideWithValue((
              uri, {
              mode = LaunchMode.platformDefault,
            }) {
              launchCallCount += 1;
              return launchResult.future;
            }),
          ],
        );

        await tester.tap(find.byType(CatchButton));
        await tester.pump();
        expect(
          tester.widget<CatchButton>(find.byType(CatchButton)).isLoading,
          isTrue,
        );

        await tester.tap(find.byType(CatchButton));
        await tester.pump();
        expect(launchCallCount, 1);

        launchResult.complete(true);
        await tester.pump();
        expect(
          tester.widget<CatchButton>(find.byType(CatchButton)).isLoading,
          isFalse,
        );
      },
    );

    testWidgets('event location route reports a thrown directions failure', (
      tester,
    ) async {
      final event = buildEvent(
        id: 'directions-error',
        meetingPoint: 'Race Course Road main gate',
        startingPointLat: 22.7196,
        startingPointLng: 75.8577,
      );

      await pumpEventsTestApp(
        tester,
        EventLocationMapRouteScreen(
          eventId: event.id,
          enableNetworkTiles: false,
        ),
        overrides: [
          eventDetailViewModelProvider(event.id).overrideWithValue(
            AsyncData<EventDetailViewModel?>(
              EventDetailViewModel(
                page: buildEventPage(event),
                event: event,
                userProfile: null,
                reviews: const [],
                isAuthenticated: false,
                isHost: false,
                isSaved: false,
                participation: null,
              ),
            ),
          ),
          externalUrlLauncherProvider.overrideWithValue(
            (uri, {mode = LaunchMode.platformDefault}) async =>
                throw StateError('launcher unavailable'),
          ),
        ],
      );

      await tester.tap(find.text('Get directions'));
      await tester.pump();

      expect(find.text('Directions didn’t open. Try again.'), findsOneWidget);
    });

    testWidgets('event location route says directions failed '
        'when the host has set no exact point', (tester) async {
      final event = buildEvent(
        id: 'directions-error-no-point',
        meetingPoint: 'Race Course Road main gate',
      );

      await pumpEventsTestApp(
        tester,
        EventLocationMapRouteScreen(
          eventId: event.id,
          enableNetworkTiles: false,
        ),
        overrides: [
          eventDetailViewModelProvider(event.id).overrideWithValue(
            AsyncData<EventDetailViewModel?>(
              EventDetailViewModel(
                page: buildEventPage(event),
                event: event,
                userProfile: null,
                reviews: const [],
                isAuthenticated: false,
                isHost: false,
                isSaved: false,
                participation: null,
              ),
            ),
          ),
          externalUrlLauncherProvider.overrideWithValue(
            (uri, {mode = LaunchMode.platformDefault}) async => false,
          ),
        ],
      );

      await tester.tap(find.text('Get directions'));
      await tester.pump();

      expect(find.text('Directions didn’t open. Try again.'), findsOneWidget);
    });

    test('event location state derives map and directions data', () {
      final event = buildEvent(
        meetingPoint: 'Race Course Road main gate',
        locationDetails: 'Look for the Catch demo pacer near the entrance.',
        startingPointLat: 22.7196,
        startingPointLng: 75.8577,
      );

      final state = EventLocationMapState.fromEvent(
        event,
        enableNetworkTiles: false,
      );

      expect(state.event, event);
      expect(state.enableNetworkTiles, isFalse);
      expect(state.startingPoint?.latitude, 22.7196);
      expect(state.startingPoint?.longitude, 75.8577);
      expect(state.locationName, 'Race Course Road main gate');
      expect(
        state.locationNotes,
        'Look for the Catch demo pacer near the entrance.',
      );
      expect(
        state.directionsUri.toString(),
        'https://www.google.com/maps/dir/?api=1&destination=22.7196%2C75.8577&travelmode=walking',
      );
    });
  });
}

class _TestPickerTile extends StatelessWidget {
  const _TestPickerTile({
    required this.icon,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  final IconData icon;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return CatchControlSurface(
      onTap: onTap,
      tone: CatchControlSurfaceTone.raised,
      padding: CatchControlMetrics.contentPadding(CatchControlSurfaceSize.md),
      semanticButton: true,
      child: Row(
        children: [
          Icon(icon, size: CatchIconSize.control, color: t.ink2),
          gapW12,
          Expanded(
            child: Text(
              value ?? placeholder,
              style: value != null
                  ? CatchTextStyles.bodyInput(context)
                  : CatchTextStyles.bodyInput(context, color: t.ink3),
            ),
          ),
          Icon(CatchIcons.disclosure, size: CatchIconSize.md, color: t.ink3),
        ],
      ),
    );
  }
}
