import 'dart:async';

import 'package:catch_events/data/places_repository.dart';
import 'package:catch_host_app/events/location_picker_screen.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/maps/location_map.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:material_ui/material_ui.dart';

void main() {
  group('LocationPickerScreen', () {
    test('stores the initial location argument', () {
      const initialLocation = LocationCoordinate(19.076, 72.8777);
      const screen = LocationPickerScreen(initialLocation: initialLocation);

      expect(screen.initialLocation, initialLocation);
    });

    testWidgets(
      'starts without a selection',
      (tester) async {
        await pumpEventsTestApp(
          tester,
          const LocationPickerScreen(loadMapTiles: false),
        );

        expect(find.byType(CatchScreen), findsOneWidget);
        expect(find.text('Pick starting point'), findsNothing);
        expect(findByTooltip('Back'), findsOneWidget);
        expect(find.text('Choose meeting location'), findsNothing);
        expect(find.text('No place chosen yet'), findsOneWidget);
        expect(
          find.text(
            'Search for a place or tap the map to set the meeting point.',
          ),
          findsOneWidget,
        );
        expect(find.byType(CatchSearchField), findsOneWidget);
        final backButtonSize = tester.getSize(find.byType(CatchIconAction));
        final searchFieldSize = tester.getSize(find.byType(CatchSearchField));
        // Beside the top bar's back circle, and no smaller.
        const targetExtent = CatchTopBarTokens.controlExtent;
        expect(searchFieldSize.height, greaterThanOrEqualTo(targetExtent));
        expect(backButtonSize, const Size.square(targetExtent));
        // On a surface of its own, or its words would lie on the map.
        expect(
          tester.getSize(
            find
                .ancestor(
                  of: find.byType(CatchSearchField),
                  matching: find.byType(CatchSurface),
                )
                .first,
          ),
          searchFieldSize,
        );
        expect(
          tester
              .widget<CatchButton>(
                find.widgetWithText(CatchButton, 'Use this place'),
              )
              .onPressed,
          isNull,
        );
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );

    testWidgets('uses the shared muted Catch map styling', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const LocationPickerScreen(loadMapTiles: false),
          ),
        ),
      );
      await tester.pump();

      final googleMap = tester.widget<gmaps.GoogleMap>(
        find.byType(gmaps.GoogleMap),
      );

      expect(googleMap.mapType, gmaps.MapType.none);
      expect(googleMap.style, LocationMapStyle.dark);
    });

    testWidgets('can render deterministic non-platform map shell', (
      tester,
    ) async {
      await pumpEventsTestApp(
        tester,
        LocationPickerScreen(
          loadMapTiles: false,
          usePlatformMapView: false,
          initialSearchQuery: 'Harbour Line Social',
          initialSearchError: obviousOfflineException(),
        ),
      );

      expect(find.byType(gmaps.GoogleMap), findsNothing);
      expect(find.text('Harbour Line Social'), findsOneWidget);
      expect(find.text('Check your internet and try again.'), findsOneWidget);
      expect(find.text('No place chosen yet'), findsOneWidget);
    });

    testWidgets('initial center does not count as a selected location', (
      tester,
    ) async {
      await pumpEventsTestApp(
        tester,
        const LocationPickerScreen(
          initialCenter: LocationCoordinate(19.076, 72.8777),
          loadMapTiles: false,
        ),
      );

      final googleMap = tester.widget<gmaps.GoogleMap>(
        find.byType(gmaps.GoogleMap),
      );

      expect(googleMap.initialCameraPosition.target.latitude, 19.076);
      expect(googleMap.initialCameraPosition.target.longitude, 72.8777);
      expect(find.text('No place chosen yet'), findsOneWidget);
      expect(
        tester
            .widget<CatchButton>(
              find.widgetWithText(CatchButton, 'Use this place'),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('updates the selected point when the map callback fires', (
      tester,
    ) async {
      await pumpEventsTestApp(
        tester,
        const LocationPickerScreen(loadMapTiles: false),
      );

      final googleMap = tester.widget<gmaps.GoogleMap>(
        find.byType(gmaps.GoogleMap),
      );
      expect(googleMap.mapType, gmaps.MapType.none);
      const selectedPoint = LocationCoordinate(19.11, 72.91);
      googleMap.onTap?.call(
        gmaps.LatLng(selectedPoint.latitude, selectedPoint.longitude),
      );
      await tester.pump();

      expect(find.text('Your pin'), findsOneWidget);
      expect(
        find.text('Use this pin, or tap somewhere else to move it.'),
        findsOneWidget,
      );
      expect(find.text('19.110000, 72.910000'), findsNothing);
      expect(
        tester
            .widget<CatchButton>(
              find.widgetWithText(CatchButton, 'Use this place'),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets(
      'uses the initial location and confirms it through navigation',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<LocationPickerResult?>(
                          builder: (_) => const LocationPickerScreen(
                            initialLocation: LocationCoordinate(
                              19.076,
                              72.8777,
                            ),
                            loadMapTiles: false,
                          ),
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await pumpFeatureUi(tester);

        await tester.tap(find.text('Open'));
        await pumpFeatureUi(tester);

        expect(find.text('Your pin'), findsOneWidget);
        expect(
          find.text('Use this pin, or tap somewhere else to move it.'),
          findsOneWidget,
        );
        expect(find.text('19.076000, 72.877700'), findsNothing);
        expect(
          tester
              .widget<CatchButton>(
                find.widgetWithText(CatchButton, 'Use this place'),
              )
              .onPressed,
          isNotNull,
        );

        await tester.tap(find.widgetWithText(CatchButton, 'Use this place'));
        await pumpFeatureUi(tester);

        expect(find.text('Open'), findsOneWidget);
      },
    );

    testWidgets('searches places and uses the selected place coordinates', (
      tester,
    ) async {
      await pumpEventsTestApp(
        tester,
        const LocationPickerScreen(loadMapTiles: false),
        overrides: [
          placesRepositoryProvider.overrideWithValue(
            const _FakePlacesRepository(
              suggestions: [
                PlaceAutocompleteSuggestion(
                  placeId: 'cubbon-park',
                  description: 'Cubbon Park, Bengaluru, Karnataka',
                  mainText: 'Cubbon Park',
                  secondaryText: 'Bengaluru, Karnataka',
                ),
              ],
              placeDetails: PlaceDetails(
                placeId: 'cubbon-park',
                displayName: 'Cubbon Park',
                formattedAddress: 'Cubbon Park, Bengaluru, Karnataka',
                location: LocationCoordinate(12.9763, 77.5929),
              ),
            ),
          ),
        ],
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Search places'),
        'Cubbon',
      );
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 350));
      await tester.pump();

      expect(find.text('Cubbon Park'), findsWidgets);
      expect(find.text('Bengaluru, Karnataka'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);

      await tester.tap(find.text('Cubbon Park'));
      await tester.pump();

      expect(find.text('Cubbon Park'), findsWidgets);
      expect(
        find.text('Use this place, or tap somewhere else to change it.'),
        findsOneWidget,
      );
      expect(find.text('12.976300, 77.592900'), findsNothing);
      expect(
        tester
            .widget<CatchButton>(
              find.widgetWithText(CatchButton, 'Use this place'),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('a search that finds nothing says so', (tester) async {
      await pumpEventsTestApp(
        tester,
        const LocationPickerScreen(loadMapTiles: false),
        overrides: [
          placesRepositoryProvider.overrideWithValue(
            const _FakePlacesRepository(
              suggestions: [],
              placeDetails: PlaceDetails(
                placeId: 'bandra-fort',
                displayName: 'Bandra Fort',
                formattedAddress: 'Bandra Fort, Mumbai',
                location: LocationCoordinate(19.042, 72.819),
              ),
            ),
          ),
        ],
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Search places'),
        'Nowhere',
      );
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 350));
      await tester.pump();
      expect(find.textContaining('didn’t find a place'), findsOneWidget);
    });

    testWidgets('uses shared offline copy when place search fails offline', (
      tester,
    ) async {
      await pumpEventsTestApp(
        tester,
        const LocationPickerScreen(loadMapTiles: false),
        overrides: [
          placesRepositoryProvider.overrideWithValue(
            _FakePlacesRepository(
              suggestions: const [],
              placeDetails: const PlaceDetails(
                placeId: 'bandra-fort',
                displayName: 'Bandra Fort',
                formattedAddress: 'Bandra Fort, Mumbai',
                location: LocationCoordinate(19.042, 72.819),
              ),
              autocompleteError: obviousOfflineException(),
            ),
          ),
        ],
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Search places'),
        'Bandra',
      );
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 350));
      await tester.pump();

      expect(find.text('Check your internet and try again.'), findsOneWidget);
      expect(find.text('The search didn’t work. Try again.'), findsNothing);
    });

    testWidgets('uses shared offline copy when place details fail offline', (
      tester,
    ) async {
      await pumpEventsTestApp(
        tester,
        const LocationPickerScreen(loadMapTiles: false),
        overrides: [
          placesRepositoryProvider.overrideWithValue(
            _FakePlacesRepository(
              suggestions: const [
                PlaceAutocompleteSuggestion(
                  placeId: 'bandra-fort',
                  description: 'Bandra Fort, Mumbai, Maharashtra',
                  mainText: 'Bandra Fort',
                  secondaryText: 'Mumbai, Maharashtra',
                ),
              ],
              placeDetails: const PlaceDetails(
                placeId: 'bandra-fort',
                displayName: 'Bandra Fort',
                formattedAddress: 'Bandra Fort, Mumbai',
                location: LocationCoordinate(19.042, 72.819),
              ),
              detailsError: obviousOfflineException(),
            ),
          ),
        ],
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Search places'),
        'Bandra',
      );
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 350));
      await tester.pump();
      await tester.tap(find.text('Bandra Fort'));
      await tester.pump();

      expect(find.text('Check your internet and try again.'), findsOneWidget);
      expect(
        find.text('That place didn’t load. Try another one.'),
        findsNothing,
      );
      expect(find.text('Bandra Fort'), findsWidgets);
    });

    testWidgets(
      'shows immediate feedback while loading selected place details',
      (tester) async {
        final detailsCompleter = Completer<PlaceDetails>();
        await pumpEventsTestApp(
          tester,
          const LocationPickerScreen(loadMapTiles: false),
          overrides: [
            placesRepositoryProvider.overrideWithValue(
              _FakePlacesRepository(
                suggestions: const [
                  PlaceAutocompleteSuggestion(
                    placeId: 'cubbon-park',
                    description: 'Cubbon Park, Bengaluru, Karnataka',
                    mainText: 'Cubbon Park',
                    secondaryText: 'Bengaluru, Karnataka',
                  ),
                ],
                placeDetails: const PlaceDetails(
                  placeId: 'cubbon-park',
                  displayName: 'Cubbon Park',
                  formattedAddress: 'Cubbon Park, Bengaluru, Karnataka',
                  location: LocationCoordinate(12.9763, 77.5929),
                ),
                detailsFuture: detailsCompleter.future,
              ),
            ),
          ],
        );

        await tester.enterText(
          find.widgetWithText(TextField, 'Search places'),
          'Cubbon',
        );
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 350));
        await tester.pump();

        await tester.tap(find.text('Cubbon Park'));
        await tester.pump();

        expect(
          find.descendant(
            of: find.widgetWithText(CatchLinkRow, 'Cubbon Park'),
            matching: find.byType(CatchLoadingIndicator),
          ),
          findsOneWidget,
        );
        expect(find.text('Selecting Cubbon Park...'), findsNothing);
        expect(
          find.text('Loading place details and moving the map.'),
          findsNothing,
        );
        expect(
          tester
              .widget<CatchButton>(
                find.widgetWithText(CatchButton, 'Use this place'),
              )
              .onPressed,
          isNull,
        );

        detailsCompleter.complete(
          const PlaceDetails(
            placeId: 'cubbon-park',
            displayName: 'Cubbon Park',
            formattedAddress: 'Cubbon Park, Bengaluru, Karnataka',
            location: LocationCoordinate(12.9763, 77.5929),
          ),
        );
        await tester.pump();

        expect(
          find.text('Use this place, or tap somewhere else to change it.'),
          findsOneWidget,
        );
        expect(
          tester
              .widget<CatchButton>(
                find.widgetWithText(CatchButton, 'Use this place'),
              )
              .onPressed,
          isNotNull,
        );
      },
    );
  });
}

class _FakePlacesRepository implements PlacesRepository {
  const _FakePlacesRepository({
    required this.suggestions,
    required this.placeDetails,
    this.detailsFuture,
    this.autocompleteError,
    this.detailsError,
  });

  final List<PlaceAutocompleteSuggestion> suggestions;
  final PlaceDetails placeDetails;
  final Future<PlaceDetails>? detailsFuture;
  final Object? autocompleteError;
  final Object? detailsError;

  @override
  Future<List<PlaceAutocompleteSuggestion>> autocomplete({
    required String input,
    required String sessionToken,
    LocationCoordinate? bias,
    String? countryIsoCode,
  }) async {
    final autocompleteError = this.autocompleteError;
    if (autocompleteError != null) throw autocompleteError;
    return suggestions;
  }

  @override
  Future<PlaceDetails> details({
    required String placeId,
    required String sessionToken,
  }) async {
    final detailsError = this.detailsError;
    if (detailsError != null) throw detailsError;
    return detailsFuture ?? placeDetails;
  }
}
