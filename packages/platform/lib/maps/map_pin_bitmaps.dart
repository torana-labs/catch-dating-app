import 'package:catch_platform/maps/location_map.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// Native map markers are bitmaps: the maps SDK takes PNG bytes, not widgets.
// catch_ui paints them (CatchMapPinRaster); this adapter hands the bytes to
// the maps adapter in the shape it takes.

/// A location pin in [activityColor] for a native map marker, with a pill
/// flag holding [label] above it when [selected].
Future<MapMarkerBitmap> buildMapPinBitmap({
  required Color activityColor,
  required Color inkColor,
  required Color shadowColor,
  required bool selected,
  required String? label,
  required double pixelRatio,
  required TextStyle textStyle,
}) async => _bitmap(
  await CatchMapPinRaster.pin(
    activityColor: activityColor,
    inkColor: inkColor,
    shadowColor: shadowColor,
    selected: selected,
    label: label,
    pixelRatio: pixelRatio,
    textStyle: textStyle,
  ),
);

/// A round cluster marker that counts the [count] pins it stands for.
Future<MapMarkerBitmap> buildMapClusterPinBitmap({
  required int count,
  required Color fillColor,
  required Color borderColor,
  required double pixelRatio,
  required TextStyle textStyle,
}) async => _bitmap(
  await CatchMapPinRaster.cluster(
    count: count,
    fillColor: fillColor,
    borderColor: borderColor,
    pixelRatio: pixelRatio,
    textStyle: textStyle,
  ),
);

MapMarkerBitmap _bitmap(CatchMapPinRaster raster) => MapMarkerBitmap(
  bytes: raster.bytes,
  logicalSize: raster.logicalSize,
  imagePixelRatio: raster.pixelRatio,
);
