import 'package:catch_platform/maps/location_map.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// Native map markers are bitmaps: the maps SDK takes PNG bytes, not widgets.
// catch_ui paints them (CatchMapPinRaster); this adapter hands the bytes to
// the maps adapter in the shape it takes.

/// A `CatchMapMarker` for a native map: a dot in the [format] colour with its
/// [label] in a pill to the right, at most [maxLabelWidth] wide. The
/// bitmap's anchor is the dot's centre.
Future<MapMarkerBitmap> buildMapPinBitmap({
  required CatchFormat format,
  required Color ground,
  required Color ink,
  required bool selected,
  required String? label,
  double maxLabelWidth = CatchMapMarker.labelMaxWidth,
  required double pixelRatio,
  required TextStyle textStyle,
}) async => _bitmap(
  await CatchMapPinRaster.pin(
    format: format,
    ground: ground,
    ink: ink,
    selected: selected,
    label: label,
    maxLabelWidth: maxLabelWidth,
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
  anchor: raster.anchor,
  imagePixelRatio: raster.pixelRatio,
);
