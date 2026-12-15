import 'dart:async';

import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/events/presentation/event_location_map_screen.dart';
import 'package:catch_dating_app/events/presentation/event_location_map_state.dart';
import 'package:catch_dating_app/events/shared/event_agenda_list.dart';
import 'package:catch_dating_app/events/shared/event_tiles/event_tiles.dart';
import 'package:catch_dating_app/pages/event/event_detail_view_model.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
              CatchStepper.actions(
                value: 75,
                onDecrease: () => decreased = true,
                onIncrease: () => increased = true,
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
      await tester.tap(find.byTooltip('Decrease duration'));
      await tester.tap(find.byTooltip('Increase duration'));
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
      // The map marker and the address row both draw the location role.
      expect(find.byIcon(CatchIcons.location), findsNWidgets(2));
      expect(find.text('Race Course Road main gate'), findsOneWidget);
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

        expect(find.byType(CatchScaffold), findsOneWidget);
        expect(find.byType(EventLocationMapLoadingBody), findsOneWidget);
        expect(find.byType(CatchSkeleton), findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.text('Get directions'), findsNothing);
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

      expect(
        find.text('Could not open directions. Please try again.'),
        findsOneWidget,
      );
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

      expect(
        find.text('Could not open directions. Please try again.'),
        findsOneWidget,
      );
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

    testWidgets('agenda and action widgets render and handle selection', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 5);
      final event = buildEvent(
        id: 'event-7',
        startTime: DateTime(now.year, now.month, now.day, 8),
        endTime: DateTime(now.year, now.month, now.day, 9),
        distanceKm: 7,
        bookedCount: 2,
      );
      String? selectedEventId;
      var footerTapped = false;

      await pumpEventsTestApp(
        tester,
        Scaffold(
          body: ListView(
            children: [
              CatchButton(
                label: 'Next',
                onPressed: () => footerTapped = true,
                fullWidth: true,
                leading: Icon(CatchIcons.forward),
              ),
              const CatchButton(
                label: 'Schedule event',
                onPressed: _noop,
                status: CatchButtonStatus.loading,
                fullWidth: true,
              ),
              SizedBox(
                height: 240,
                child: CustomScrollView(
                  slivers: [
                    EventAgendaSliverList(
                      events: guestEventCardsOf([event]),
                      badgeLabel: 'VIEW',
                      today: now,
                      onEventSelected: (selected) =>
                          selectedEventId = selected.eventId,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('CARTER ROAD'), findsOneWidget);
      expect(find.text(event.eventFormat.label), findsOneWidget);
      expect(
        find.byKey(const ValueKey('event_date_rail_card.decision')),
        findsOneWidget,
      );
      expect(find.text('FREE'), findsOneWidget);
      expect(find.text('VIEW'), findsNothing);
      expect(find.text('Next'), findsOneWidget);
      // A loading button keeps its label laid out, hidden, under the spinner.
      expect(find.text('Schedule event').hitTestable(), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is CatchButton && widget.isLoading,
        ),
        findsOneWidget,
      );

      await tester.tap(find.text(event.eventFormat.label));
      await tester.tap(find.text('Next'));
      await tester.pump();

      expect(selectedEventId, 'event-7');
      expect(footerTapped, isTrue);
    });

    testWidgets('agenda list sorts events and forwards selected-event taps', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 5);
      final laterRun = buildEvent(
        id: 'event-later',
        startTime: DateTime(now.year, now.month, now.day, 10),
        endTime: DateTime(now.year, now.month, now.day, 11),
        meetingPoint: 'Later start',
      );
      final soonerRun = buildEvent(
        id: 'event-sooner',
        startTime: DateTime(now.year, now.month, now.day, 8),
        endTime: DateTime(now.year, now.month, now.day, 9),
        meetingPoint: 'Sooner start',
      );
      String? tappedEventId;

      await pumpEventsTestApp(
        tester,
        Scaffold(
          body: SizedBox(
            height: 360,
            child: CustomScrollView(
              slivers: [
                EventAgendaSliverList(
                  events: guestEventCardsOf([laterRun, soonerRun]),
                  today: now,
                  onEventSelected: (selected) =>
                      tappedEventId = selected.eventId,
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.getTopLeft(find.text('SOONER START')).dy <
            tester.getTopLeft(find.text('LATER START')).dy,
        isTrue,
      );

      await tester.tap(find.text('SOONER START'));
      await tester.pump();

      expect(tappedEventId, 'event-sooner');
      final tickets = tester
          .widgetList<EventDateRailCard>(find.byType(EventDateRailCard))
          .toList(growable: false);
      expect(tickets.map((ticket) => ticket.stripPosition), [
        EventDateRailCardStripPosition.first,
        EventDateRailCardStripPosition.last,
      ]);
    });

    testWidgets('agenda list renders provided club names in global context', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 5);
      final event = buildEvent(
        id: 'event-with-club',
        startTime: DateTime(now.year, now.month, now.day, 8),
        meetingPoint: 'Global surface start',
      );

      await pumpEventsTestApp(
        tester,
        Scaffold(
          body: SizedBox(
            height: 300,
            child: CustomScrollView(
              slivers: [
                EventAgendaSliverList(
                  events: guestEventCardsOf([event]),
                  today: now,
                  showOrganizerName: true,
                  organizerNameBuilder: (_) => 'Stride Social',
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('GLOBAL SURFACE START'), findsNothing);
      expect(find.text('STRIDE SOCIAL'), findsOneWidget);
      expect(find.text(event.eventFormat.label), findsOneWidget);
    });

    testWidgets('event action card renders badges, meta, and actions', (
      tester,
    ) async {
      var actionTapped = false;
      final event = buildEvent(
        startTime: DateTime.now().add(const Duration(days: 1)),
        meetingPoint: 'Race Course Road',
      );

      await pumpEventsTestApp(
        tester,
        Scaffold(
          body: SizedBox(
            width: 380,
            child: EventActionCard(
              title: event.title,
              subtitle: 'Stride Social',
              badges: const [
                EventActionCardBadge(
                  label: 'Next event',
                  tone: CatchBadgeTone.brand,
                ),
              ],
              metaRows: [
                [
                  CatchMetaEntry(
                    icon: CatchIcons.time,
                    label: event.timeRangeLabel,
                  ),
                ],
              ],
              actions: [
                EventActionCardAction(
                  label: 'View event',
                  icon: CatchIcons.forward,
                  onPressed: () => actionTapped = true,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text(event.title), findsOneWidget);
      expect(find.text('Stride Social'), findsOneWidget);
      expect(find.text('Next event'), findsOneWidget);
      expect(find.text('View event'), findsOneWidget);

      await tester.tap(find.text('View event'));
      await tester.pump();

      expect(actionTapped, isTrue);
    });
  });
}

void _noop() {}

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
                  ? CatchTextStyles.bodyLead(context)
                  : CatchTextStyles.bodyLead(context, color: t.ink3),
            ),
          ),
          Icon(CatchIcons.disclosure, size: CatchIconSize.md, color: t.ink3),
        ],
      ),
    );
  }
}
