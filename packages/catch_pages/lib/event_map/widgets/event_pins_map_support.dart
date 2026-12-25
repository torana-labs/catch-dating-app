part of 'event_pins_map.dart';

class _EventMapPinIconKey {
  const _EventMapPinIconKey({
    required this.activityKindName,
    required this.selected,
    required this.label,
    required this.maxLabelWidth,
  });

  final String activityKindName;
  final bool selected;
  final String? label;
  final double maxLabelWidth;

  @override
  bool operator ==(Object other) {
    return other is _EventMapPinIconKey &&
        other.activityKindName == activityKindName &&
        other.selected == selected &&
        other.label == label &&
        other.maxLabelWidth == maxLabelWidth;
  }

  @override
  int get hashCode =>
      Object.hash(activityKindName, selected, label, maxLabelWidth);
}

class _MapMarkerGroup {
  _MapMarkerGroup._({
    required this.id,
    required this.items,
    required this.center,
    required this.isCluster,
  });

  factory _MapMarkerGroup.single(EventMapPinItem item) {
    return _MapMarkerGroup._(
      id: item.mapId,
      items: [item],
      center: item.coordinate,
      isCluster: false,
    );
  }

  factory _MapMarkerGroup.cluster({
    required String id,
    required List<EventMapPinItem> items,
  }) {
    final lat =
        items
            .map((item) => item.coordinate.latitude)
            .reduce((left, right) => left + right) /
        items.length;
    final lng =
        items
            .map((item) => item.coordinate.longitude)
            .reduce((left, right) => left + right) /
        items.length;
    return _MapMarkerGroup._(
      id: id,
      items: List.unmodifiable(items),
      center: LocationCoordinate(lat, lng),
      isCluster: true,
    );
  }

  final String id;
  final List<EventMapPinItem> items;
  final LocationCoordinate center;
  final bool isCluster;
}

List<_MapMarkerGroup> _eventMapMarkerGroups(
  List<EventMapPinItem> pinnedItems,
  double cameraZoom,
) {
  if (pinnedItems.length < 6 || cameraZoom >= 14) {
    return [for (final item in pinnedItems) _MapMarkerGroup.single(item)];
  }
  final cellDegrees = _clusterCellDegrees(cameraZoom);
  final buckets = <String, List<EventMapPinItem>>{};
  for (final item in pinnedItems) {
    final lat = item.coordinate.latitude;
    final lng = item.coordinate.longitude;
    final key = '${(lat / cellDegrees).floor()}:${(lng / cellDegrees).floor()}';
    buckets.putIfAbsent(key, () => <EventMapPinItem>[]).add(item);
  }

  return [
    for (final entry in buckets.entries)
      if (entry.value.length == 1)
        _MapMarkerGroup.single(entry.value.single)
      else
        _MapMarkerGroup.cluster(
          id: 'cluster-${entry.key}-${entry.value.length}',
          items: entry.value,
        ),
  ];
}

@visibleForTesting
List<int> eventMapMarkerGroupSizes(
  List<EventMapPinItem> pinnedItems, {
  required double cameraZoom,
}) => _eventMapMarkerGroups(
  pinnedItems,
  cameraZoom,
).map((group) => group.items.length).toList(growable: false);

/// Spreads the fallback map's pins down the canvas, one to a row, so their
/// labels never meet. A row starts at its own point across the width and moves
/// back when its label would pass the far edge.
class _EventFixturePinLayoutDelegate extends MultiChildLayoutDelegate {
  _EventFixturePinLayoutDelegate({
    required this.pinCount,
    required this.chromeTop,
  });

  final int pinCount;

  /// What the screen's controls cover at the top.
  final double chromeTop;

  static const List<double> _rowStarts = [0.52, 0.34, 0.2, 0.56, 0.42];

  /// Rows end here, above the picked event's card.
  static const double _rowsEnd = 0.58;

  @override
  void performLayout(Size size) {
    const gutter = CatchSpacing.s4;
    final rowsTop = chromeTop + CatchSpacing.s6;
    final rowHeight =
        math.max(0, size.height * _rowsEnd - rowsTop) / math.max(1, pinCount);
    final loose = BoxConstraints(
      maxWidth: math.max(0, size.width - gutter * 2),
      maxHeight: size.height,
    );
    for (var index = 0; index < pinCount; index += 1) {
      if (!hasChild(index)) continue;
      final pin = layoutChild(index, loose);
      final start = size.width * _rowStarts[index % _rowStarts.length];
      positionChild(
        index,
        Offset(
          math.max(gutter, math.min(start, size.width - gutter - pin.width)),
          rowsTop + rowHeight * (index + 0.5) - pin.height / 2,
        ),
      );
    }
  }

  @override
  bool shouldRelayout(covariant _EventFixturePinLayoutDelegate oldDelegate) =>
      pinCount != oldDelegate.pinCount || chromeTop != oldDelegate.chromeTop;
}

@visibleForTesting
double eventMapFixtureRingSize({
  required double? radiusKm,
  required Size viewport,
}) {
  final requested = _eventMapFixtureRequestedRingSize(radiusKm);
  final available = CatchLayout.distanceRingAvailableDiameterFor(viewport);
  return math.min(requested, available);
}

double _eventMapFixtureRequestedRingSize(double? radiusKm) {
  return switch (radiusKm) {
    null => CatchLayout.distanceRingDefaultSize,
    <= 1 => 150.0,
    <= 3 => 290.0,
    <= 5 => 460.0,
    _ => 640.0,
  };
}

bool _canSelectMapItem(
  EventMapPinItem item, {
  required ValueChanged<Event>? onEventSelected,
  required ValueChanged<ExternalEvent>? onExternalEventSelected,
}) => switch (item) {
  EventMapItem() => onEventSelected != null,
  ExternalEventMapItem() => onExternalEventSelected != null,
};

void _selectMapItem(
  EventMapPinItem item, {
  required ValueChanged<Event>? onEventSelected,
  required ValueChanged<ExternalEvent>? onExternalEventSelected,
}) {
  switch (item) {
    case EventMapItem(:final event):
      onEventSelected?.call(event);
    case ExternalEventMapItem(:final event):
      onExternalEventSelected?.call(event);
  }
}

bool _samePoint(LocationCoordinate a, LocationCoordinate b) =>
    a.latitude == b.latitude && a.longitude == b.longitude;

bool _sameEventMapCoordinates(
  List<EventMapPinItem> previous,
  List<EventMapPinItem> next,
) {
  if (identical(previous, next)) return true;
  if (previous.length != next.length) return false;
  final previousCoordinates = {
    for (final item in previous)
      '${item.mapId}:${item.coordinate.latitude}:${item.coordinate.longitude}',
  };
  final nextCoordinates = {
    for (final item in next)
      '${item.mapId}:${item.coordinate.latitude}:${item.coordinate.longitude}',
  };
  return previousCoordinates.length == nextCoordinates.length &&
      previousCoordinates.containsAll(nextCoordinates);
}

double _clusterCellDegrees(double zoom) {
  final clampedZoom = zoom.clamp(10.0, 14.0);
  final t = (clampedZoom - 10.0) / 4.0;
  return 0.045 - (0.033 * t);
}

@visibleForTesting
LocationCoordinate eventMapCoordinateNorthOf(
  LocationCoordinate center, {
  required double distanceMeters,
}) {
  const earthRadiusMeters = 6371008.8;
  final latitudeDeltaDegrees =
      (distanceMeters / earthRadiusMeters) * (180 / math.pi);
  return LocationCoordinate(
    (center.latitude + latitudeDeltaDegrees).clamp(-90.0, 90.0),
    center.longitude,
  );
}

@visibleForTesting
List<LocationCoordinate> eventMapRingBoundsCoordinates(
  LocationCoordinate center, {
  required double distanceMeters,
}) {
  const earthRadiusMeters = 6371008.8;
  final latitudeRadians = center.latitude * math.pi / 180;
  final latitudeDelta = (distanceMeters / earthRadiusMeters) * (180 / math.pi);
  final longitudeScale = math.max(math.cos(latitudeRadians).abs(), 0.01);
  final longitudeDelta =
      (distanceMeters / (earthRadiusMeters * longitudeScale)) * (180 / math.pi);
  return <LocationCoordinate>[
    LocationCoordinate(
      (center.latitude + latitudeDelta).clamp(-90.0, 90.0),
      center.longitude,
    ),
    LocationCoordinate(
      center.latitude,
      (center.longitude + longitudeDelta).clamp(-180.0, 180.0),
    ),
    LocationCoordinate(
      (center.latitude - latitudeDelta).clamp(-90.0, 90.0),
      center.longitude,
    ),
    LocationCoordinate(
      center.latitude,
      (center.longitude - longitudeDelta).clamp(-180.0, 180.0),
    ),
  ];
}
