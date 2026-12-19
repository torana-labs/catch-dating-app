import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:catch_platform/maps/location_map.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// Native map markers are bitmaps: the maps SDK takes PNG bytes, not widgets,
// so the pins are painted here, beside the maps adapter that consumes them.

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
}) async {
  final flagLabel = label?.trim();
  final hasFlag = selected && flagLabel != null && flagLabel.isNotEmpty;
  final pinSize = selected
      ? CatchLayout.activityMapPinSelectedSize
      : CatchLayout.activityMapPinRestingSize;
  final canvasPadding = CatchLayout.activityMapPinNativeCanvasPadding;
  final flagHorizontalPadding = CatchSpacing.s2;
  final flagVerticalPadding = CatchSpacing.s1;
  final flagGap = CatchSpacing.micro2;
  final maxFlagWidth = CatchLayout.activityMapPinFlagMaxWidth;
  final iconData = CatchIcons.location;

  TextPainter? flagPainter;
  double flagWidth = 0;
  double flagHeight = 0;
  if (hasFlag) {
    flagPainter = TextPainter(
      text: TextSpan(text: flagLabel, style: textStyle),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout(maxWidth: maxFlagWidth - flagHorizontalPadding * 2);
    flagWidth = math.min(
      maxFlagWidth,
      flagPainter.width + flagHorizontalPadding * 2,
    );
    flagHeight = flagPainter.height + flagVerticalPadding * 2;
  }

  final logicalWidth = math.max(pinSize, flagWidth) + canvasPadding * 2;
  final logicalHeight =
      pinSize + canvasPadding * 2 + (hasFlag ? flagHeight + flagGap : 0);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(pixelRatio);

  if (hasFlag && flagPainter != null) {
    final flagRect = Rect.fromLTWH(
      (logicalWidth - flagWidth) / 2,
      canvasPadding,
      flagWidth,
      flagHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        flagRect,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        const Radius.circular(CatchRadius.pill),
      ),
      Paint()..color = inkColor,
    );
    flagPainter.paint(
      canvas,
      Offset(
        flagRect.left + flagHorizontalPadding,
        flagRect.top + flagVerticalPadding,
      ),
    );
  }

  final iconPainter = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(iconData.codePoint),
      // Native map marker bitmaps serialize the icon font into a PNG through
      // the design-system's raster-art seam; this is not user-visible text.
      style: CatchTextStyles.iconRasterGlyph(
        icon: iconData,
        size: pinSize,
        color: activityColor,
        shadows: [
          Shadow(
            color: shadowColor,
            blurRadius: CatchLayout.activityMapPinShadowBlur,
            offset: const Offset(0, CatchLayout.activityMapPinShadowDy),
          ),
        ],
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout(minWidth: pinSize, maxWidth: pinSize);
  iconPainter.paint(
    canvas,
    Offset(
      (logicalWidth - pinSize) / 2,
      canvasPadding + (hasFlag ? flagHeight + flagGap : 0),
    ),
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (logicalWidth * pixelRatio).ceil(),
    (logicalHeight * pixelRatio).ceil(),
  );
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  final bytes = byteData?.buffer.asUint8List();
  if (bytes == null || bytes.isEmpty) {
    throw StateError('Unable to render event map pin bitmap');
  }
  return MapMarkerBitmap(
    bytes: bytes,
    logicalSize: Size(logicalWidth, logicalHeight),
    imagePixelRatio: pixelRatio,
  );
}

/// A round cluster marker that counts the [count] pins it stands for.
Future<MapMarkerBitmap> buildMapClusterPinBitmap({
  required int count,
  required Color fillColor,
  required Color borderColor,
  required double pixelRatio,
  required TextStyle textStyle,
}) async {
  const logicalSize = CatchSpacing.s10;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);
  const center = Offset(logicalSize / 2, logicalSize / 2);
  canvas.drawCircle(center, logicalSize / 2, Paint()..color = borderColor);
  canvas.drawCircle(
    center,
    logicalSize / 2 - CatchStroke.selection,
    Paint()..color = fillColor,
  );
  final painter = TextPainter(
    text: TextSpan(text: '$count', style: textStyle),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout(maxWidth: logicalSize);
  painter.paint(
    canvas,
    Offset(
      (logicalSize - painter.width) / 2,
      (logicalSize - painter.height) / 2,
    ),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (logicalSize * pixelRatio).ceil(),
    (logicalSize * pixelRatio).ceil(),
  );
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  final bytes = byteData?.buffer.asUint8List();
  if (bytes == null || bytes.isEmpty) {
    throw StateError('Unable to render event cluster marker bitmap');
  }
  return MapMarkerBitmap(
    bytes: bytes,
    logicalSize: const Size.square(logicalSize),
    imagePixelRatio: pixelRatio,
  );
}
