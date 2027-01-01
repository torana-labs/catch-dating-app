import 'dart:async';

import 'package:catch_events/data/places_repository.dart'
    show PlaceAutocompleteSuggestion;
import 'package:catch_host_app/events/location_picker_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/maps/location_map.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class LocationPickerScreen extends ConsumerStatefulWidget {
  const LocationPickerScreen({
    super.key,
    this.countryIsoCode,
    this.initialLocation,
    this.initialCenter,
    this.initialLabel,
    this.initialSearchQuery,
    this.initialSearchError,
    this.usePlatformMapView = true,
    this.loadMapTiles = true,
  });

  /// ISO country code used to scope meeting-point search suggestions.
  final String? countryIsoCode;

  /// If provided, the map opens centred on this pin.
  final LocationCoordinate? initialLocation;

  /// If provided without [initialLocation], the map opens centred here without
  /// treating it as an already selected meeting location.
  final LocationCoordinate? initialCenter;

  /// Existing attendee-facing name for [initialLocation], if known.
  final String? initialLabel;

  /// Optional deterministic search query for tests and visual captures.
  final String? initialSearchQuery;

  /// Optional deterministic search failure for tests and visual captures.
  final Object? initialSearchError;

  /// Use the Google Maps platform view. Tests/captures can disable this to
  /// render the picker chrome without platform-view channels.
  final bool usePlatformMapView;

  /// Retained as a test hook while the screen uses the Google Maps SDK.
  final bool loadMapTiles;

  @override
  ConsumerState<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

@immutable
class LocationPickerResult {
  const LocationPickerResult({
    required this.coordinate,
    this.name,
    this.address,
    this.placeId,
  });

  final LocationCoordinate coordinate;
  final String? name;
  final String? address;
  final String? placeId;

  String? get displayName => _trimToNull(name) ?? _trimToNull(address);
}

class _LocationPickerScreenState extends ConsumerState<LocationPickerScreen> {
  String _query = '';
  LocationCoordinate? _selected;
  String? _selectedLabel;
  String? _selectedAddress;
  String? _selectedPlaceId;
  LocationMapController? _mapController;
  Timer? _searchDebounce;
  String _sessionToken = _newSessionToken();
  var _suggestions = <PlaceAutocompleteSuggestion>[];
  var _searching = false;

  /// The last search ran and found nothing.
  var _nothingFound = false;
  PlaceAutocompleteSuggestion? _pendingSuggestion;
  String? _searchError;

  LocationCoordinate get _defaultCenter {
    final city = defaultCityDataForMarket();
    return LocationCoordinate(city.latitude, city.longitude);
  }

  String get _countryIsoCode =>
      widget.countryIsoCode ?? defaultCityDataForMarket().countryIsoCode;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialLocation;
    _selectedLabel = _trimToNull(widget.initialLabel);
    final initialSearchQuery = _trimToNull(widget.initialSearchQuery);
    _query = _selectedLabel ?? initialSearchQuery ?? '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final initialSearchError = widget.initialSearchError;
    if (_searchError == null && initialSearchError != null) {
      _searchError = _placeSearchFailureText(context.l10n, initialSearchError);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    // GoogleMap owns disposal of its controller; clear only our reference.
    _mapController = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final initialCameraTarget =
        widget.initialLocation ?? widget.initialCenter ?? _defaultCenter;
    final hasInitialCameraHint =
        widget.initialLocation != null || widget.initialCenter != null;
    final mapLayer = widget.usePlatformMapView
        ? LocationMap(
            initialCenter: initialCameraTarget,
            initialZoom: hasInitialCameraHint ? 15 : 12,
            markers: {
              if (_selected != null)
                MapMarker(
                  id: 'selected-starting-point',
                  position: _selected!,
                  hue: MapMarkerHue.orange,
                ),
            },
            mapType: widget.loadMapTiles
                ? LocationMapType.normal
                : LocationMapType.none,
            onMapCreated: (controller) => _mapController = controller,
            onTap: _setSelectedPoint,
          )
        : const CatchSurface(
            block: CatchSurfaceBlock.band,
            color: CatchSurfaceColor.tile,
            padding: CatchSurfacePadding.none,
            child: SizedBox.shrink(),
          );

    return CatchScreen.fullBleed(
      body: Stack(
        children: [
          Positioned.fill(child: mapLayer),
          Positioned(
            top: CatchSpacing.s4,
            left: CatchSpacing.s4,
            right: CatchSpacing.s4,
            child: SafeArea(
              bottom: false,
              child: MapPickerSearchRow(
                onBack: () => hostWorkspaceBack(context),
                searchPanel: PlaceSearchSection(
                  query: _query,
                  suggestions: _suggestions,
                  searching: _searching,
                  choosing: _pendingSuggestion,
                  nothingFound: _nothingFound,
                  errorText: _searchError,
                  onChanged: _onSearchChanged,
                  onSuggestionSelected: _selectSuggestion,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: CatchSpacing.s4,
            left: CatchSpacing.s4,
            right: CatchSpacing.s4,
            child: SafeArea(
              top: false,
              child: SelectedPointSection(
                selectedLabel: _selectedLabel,
                hasSelection: _selected != null,
                onConfirm: _selected == null || _pendingSuggestion != null
                    ? null
                    : () => hostWorkspaceDone(
                        context,
                        LocationPickerResult(
                          coordinate: _selected!,
                          name: _selectedLabel,
                          address: _selectedAddress,
                          placeId: _selectedPlaceId,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _setSelectedPoint(
    LocationCoordinate point, {
    String? label,
    String? address,
    String? placeId,
  }) {
    setState(() {
      _selected = point;
      _selectedLabel = _trimToNull(label);
      _selectedAddress = _trimToNull(address);
      _selectedPlaceId = _trimToNull(placeId);
      _suggestions = const [];
      _pendingSuggestion = null;
      _searchError = null;
      _searching = false;
      _nothingFound = false;
    });
    _searchDebounce?.cancel();
    if (_selectedLabel == null) {
      _query = '';
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _query = value;
    _nothingFound = false;
    final query = value.trim();
    if (query.length < 2) {
      setState(() {
        _suggestions = const [];
        _searchError = null;
        _searching = false;
        _pendingSuggestion = null;
      });
      return;
    }
    setState(() {
      _suggestions = const [];
      _searchError = null;
      _searching = true;
    });
    _searchDebounce = Timer(
      CatchMotion.searchDebounce,
      () => _searchPlaces(query),
    );
  }

  Future<void> _searchPlaces(String query) async {
    setState(() {
      _searching = true;
      _searchError = null;
    });

    try {
      // provider-graph: ownership-widget-async:_LocationPickerScreenState._searchPlaces:await:locationPickerControllerProvider.autocomplete watch CAT156 -- Existing bounded review signal at _LocationPickerScreenState._searchPlaces (await:locationPickerControllerProvider.autocomplete). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final results = await ref
          .read(locationPickerControllerProvider)
          .autocomplete(
            input: query,
            sessionToken: _sessionToken,
            bias:
                _selected ??
                widget.initialLocation ??
                widget.initialCenter ??
                _defaultCenter,
            countryIsoCode: _countryIsoCode,
          );
      if (!mounted || _query.trim() != query) return;
      setState(() {
        _suggestions = results;
        _nothingFound = results.isEmpty;
        _searching = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _suggestions = const [];
        _searching = false;
        _searchError = _placeSearchFailureText(context.l10n, error);
      });
    }
  }

  Future<void> _selectSuggestion(PlaceAutocompleteSuggestion suggestion) async {
    final label = _suggestionLabel(suggestion, context.l10n);
    setState(() {
      _pendingSuggestion = suggestion;
      _suggestions = const [];
      _searching = false;
      _searchError = null;
    });
    FocusScope.of(context).unfocus();

    try {
      // provider-graph: ownership-widget-async:_LocationPickerScreenState._selectSuggestion:await:locationPickerControllerProvider.details watch CAT156 -- Existing bounded review signal at _LocationPickerScreenState._selectSuggestion (await:locationPickerControllerProvider.details). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      final place = await ref
          .read(locationPickerControllerProvider)
          .details(placeId: suggestion.placeId, sessionToken: _sessionToken);
      if (!mounted) return;
      _sessionToken = _newSessionToken();
      final displayName = place.displayName.isNotEmpty
          ? place.displayName
          : label;
      _query = displayName;
      _setSelectedPoint(
        place.location,
        label: displayName,
        address: place.formattedAddress,
        placeId: place.placeId,
      );
      await _mapController?.animateTo(place.location, zoom: 16);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pendingSuggestion = null;
        _suggestions = [suggestion];
        _searching = false;
        _searchError = _placeDetailsFailureText(context.l10n, error);
      });
    }
  }
}

String _newSessionToken() => 'places-${DateTime.now().microsecondsSinceEpoch}';

String? _trimToNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}

String _suggestionLabel(
  PlaceAutocompleteSuggestion suggestion,
  AppLocalizations l10n,
) {
  if (suggestion.mainText.isNotEmpty) return suggestion.mainText;
  if (suggestion.description.isNotEmpty) return suggestion.description;
  return l10n.eventsLocationPickerSelectedPlace;
}

String _placeSearchFailureText(AppLocalizations l10n, Object error) {
  return _locationPickerFailureText(
    l10n,
    error,
    fallback: l10n.eventsLocationPickerSearchFailure,
  );
}

String _placeDetailsFailureText(AppLocalizations l10n, Object error) {
  return _locationPickerFailureText(
    l10n,
    error,
    fallback: l10n.eventsLocationPickerDetailsFailure,
  );
}

String _locationPickerFailureText(
  AppLocalizations l10n,
  Object error, {
  required String fallback,
}) {
  final descriptor = appErrorDescriptor(
    error,
    l10n: l10n,
    context: AppErrorContext.event,
  );
  if (descriptor.title == l10n.coreAppErrorMessageVisiblecopyConnectionIssue) {
    return descriptor.message;
  }
  return fallback;
}

class MapPickerSearchRow extends StatelessWidget {
  const MapPickerSearchRow({
    super.key,
    required this.searchPanel,
    required this.onBack,
  });

  final Widget searchPanel;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: CatchTopBarTokens.controlGap,
      children: [
        CatchTopBarBackAction(CatchTopBarBack(onPressed: onBack)),
        Expanded(child: searchPanel),
      ],
    );
  }
}

/// The search over the map and, under it, what it found, that it found nothing
/// or why it failed.
class PlaceSearchSection extends StatelessWidget {
  const PlaceSearchSection({
    super.key,
    required this.query,
    required this.suggestions,
    required this.onChanged,
    required this.onSuggestionSelected,
    this.searching = false,
    this.choosing,
    this.nothingFound = false,
    this.errorText,
  });

  final String query;
  final List<PlaceAutocompleteSuggestion> suggestions;
  final bool searching;

  /// The place whose details are on their way.
  final PlaceAutocompleteSuggestion? choosing;
  final bool nothingFound;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final ValueChanged<PlaceAutocompleteSuggestion> onSuggestionSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final choosing = this.choosing;
    // Place autocomplete returns at most five predictions, so the list never
    // needs to scroll.
    final places = choosing == null ? suggestions : [choosing];
    final looking = searching && places.isEmpty;
    final found = [
      if (errorText case final error?)
        CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
      if (nothingFound) CatchText(l10n.eventsLocationPickerNothingFound),
      for (final place in places)
        CatchLinkRow(
          title: place.mainText.isNotEmpty ? place.mainText : place.description,
          support: place.secondaryText.isEmpty ? null : place.secondaryText,
          icon: CatchIcons.location,
          busy: choosing != null,
          onTap: () {
            if (choosing == null) onSuggestionSelected(place);
          },
        ),
    ];
    return CatchStack(
      children: [
        // The map shows through a bare field, so it sits on the surface what it
        // found has.
        CatchSurface(
          block: CatchSurfaceBlock.floating,
          padding: CatchSurfacePadding.none,
          child: CatchSearchField(
            value: query,
            contract:
                CatchContractConstraints.placesAutocompleteCallablePayloadInput,
            semanticLabel:
                l10n.eventsLocationPickerScreenTitleSearchForAMeeting,
            placeholder:
                l10n.eventsLocationPickerScreenPlaceholderSearchForAMeeting,
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
          ),
        ),
        if (found.isNotEmpty || looking)
          CatchSurface(
            block: CatchSurfaceBlock.floating,
            padding: CatchSurfacePadding.none,
            child: CatchSection(
              more: looking
                  ? CatchSectionMore(
                      label: l10n.eventsLocationPickerSearching,
                      status: CatchButtonStatus.loading,
                      onPressed: () {},
                    )
                  : null,
              children: found,
            ),
          ),
      ],
    );
  }
}

/// The chosen place, or what to do to choose one, over the button that takes
/// it.
class SelectedPointSection extends StatelessWidget {
  const SelectedPointSection({
    super.key,
    required this.hasSelection,
    required this.selectedLabel,
    required this.onConfirm,
  });

  final bool hasSelection;
  final String? selectedLabel;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSurface(
      block: CatchSurfaceBlock.floating,
      padding: CatchSurfacePadding.md,
      child: CatchStack(
        children: [
          CatchText(
            !hasSelection
                ? l10n.eventsLocationPickerScreenTitleNoLocationSelected
                : selectedLabel ??
                      l10n.eventsLocationPickerScreenTitlePinnedLocation,
            variant: CatchTextVariant.titleRow,
          ),
          CatchText(
            !hasSelection
                ? l10n.eventsLocationPickerScreenSubtitleSearchForAPlace
                : selectedLabel == null
                ? l10n.eventsLocationPickerScreenSubtitleConfirmThisMapPin
                : l10n.eventsLocationPickerScreenSubtitleConfirmThisPlaceOr,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          CatchButton(
            label: l10n.eventsLocationPickerScreenLabelConfirmLocation,
            onPressed: onConfirm,
            fullWidth: true,
          ),
        ],
      ),
    );
  }
}
