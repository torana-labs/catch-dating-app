import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_map_marker.dart';
import 'package:flutter/widgets.dart';

/// A map marker's picture for a native maps SDK, which takes PNG bytes, not
/// widgets: the [bytes], the [logicalSize] they stand for on the map, the
/// [anchor] that sits on the place, and the [pixelRatio] they were painted at. catch_platform's maps adapter hands it
/// to the SDK; the picture is drawn here, with the rest of the system's
/// drawing.
@immutable
class CatchMapPinRaster {
  const CatchMapPinRaster._({
    required this.bytes,
    required this.logicalSize,
    required this.anchor,
    required this.pixelRatio,
  });

  final Uint8List bytes;
  final Size logicalSize;

  /// The point of the picture that sits on the place, as fractions of
  /// [logicalSize].
  final Offset anchor;
  final double pixelRatio;

  /// A [CatchMapMarker] for a native map: the same dot, ring, shadow and
  /// label pill, painted from the marker's own decorations.
  ///
  /// [ground] fills the ring and a resting pill. [textStyle] is the label's
  /// type role; its colour comes from [ink], or the format's ink when
  /// [selected]. The label keeps the standard text size, as a map's own
  /// labels do. Its pill stops at [maxLabelWidth].
  static Future<CatchMapPinRaster> pin({
    required CatchFormat format,
    required Color ground,
    required Color ink,
    required bool selected,
    required String? label,
    double maxLabelWidth = CatchMapMarker.labelMaxWidth,
    required double pixelRatio,
    required TextStyle textStyle,
  }) async {
    final text = label?.trim() ?? '';
    // Room for the shadow, which spreads past its blur by its drop.
    const margin = CatchSpacing.s2;
    final dotExtent = CatchMapMarker.dotExtent(selected: selected);

    final painter = text.isEmpty
        ? null
        : (TextPainter(
            text: TextSpan(
              text: text,
              style: textStyle.copyWith(color: selected ? format.ink : ink),
            ),
            maxLines: 1,
            ellipsis: '…',
            textDirection: TextDirection.ltr,
            textScaler: TextScaler.noScaling,
          )..layout(
            maxWidth: math.max(
              0,
              maxLabelWidth - CatchMapMarker.labelPadding * 2,
            ),
          ));
    final pillSize = painter == null
        ? Size.zero
        : Size(
            painter.width + CatchMapMarker.labelPadding * 2,
            CatchMapMarker.labelHeight,
          );
    final markerHeight = math.max(dotExtent, pillSize.height);
    // Whole pixels, so the bitmap covers exactly the size it stands for.
    final logicalSize = Size(
      (margin * 2 +
              dotExtent +
              (painter == null ? 0 : CatchMapMarker.labelGap + pillSize.width))
          .ceilToDouble(),
      (margin * 2 + markerHeight).ceilToDouble(),
    );
    final centerY = logicalSize.height / 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixelRatio);
    void decorate(BoxDecoration decoration, Rect rect) {
      final box = decoration.createBoxPainter();
      box.paint(canvas, rect.topLeft, ImageConfiguration(size: rect.size));
      box.dispose();
    }

    decorate(
      CatchMapMarker.dotDecoration(format, ground: ground),
      Rect.fromLTWH(margin, centerY - dotExtent / 2, dotExtent, dotExtent),
    );
    if (painter != null) {
      final pill =
          Offset(
            margin + dotExtent + CatchMapMarker.labelGap,
            centerY - pillSize.height / 2,
          ) &
          pillSize;
      decorate(
        CatchMapMarker.labelDecoration(
          format,
          ground: ground,
          selected: selected,
        ),
        pill,
      );
      painter.paint(
        canvas,
        Offset(
          pill.left + CatchMapMarker.labelPadding,
          centerY - painter.height / 2,
        ),
      );
      painter.dispose();
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (logicalSize.width * pixelRatio).ceil(),
      (logicalSize.height * pixelRatio).ceil(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    final bytes = byteData?.buffer.asUint8List();
    if (bytes == null || bytes.isEmpty) {
      throw StateError('Unable to render event map pin bitmap');
    }
    return CatchMapPinRaster._(
      bytes: bytes,
      logicalSize: logicalSize,
      anchor: Offset(
        (margin + CatchMapMarker.anchorX(selected: selected)) /
            logicalSize.width,
        0.5,
      ),
      pixelRatio: pixelRatio,
    );
  }

  /// A round cluster marker that counts the [count] pins it stands for.
  static Future<CatchMapPinRaster> cluster({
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
    return CatchMapPinRaster._(
      bytes: bytes,
      logicalSize: const Size.square(logicalSize),
      anchor: const Offset(0.5, 0.5),
      pixelRatio: pixelRatio,
    );
  }
}
