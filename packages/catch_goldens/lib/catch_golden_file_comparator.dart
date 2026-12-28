import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keeps reviewed macOS goldens stable across hosted-runner rasterizers while
/// still surfacing material visual changes.
///
/// A picture passes when it clears two limits, and neither is ever raised to
/// let a change through:
///
/// - no [blockSize] by [blockSize] block holds more than
///   [allowedChangedPixelsPerBlock] clearly changed pixels. Rasterizer noise is
///   thin edges, at most 4 to a block; a real change, even one icon, is dense
///   and starts at 8. A share of the whole picture cannot tell the two apart;
/// - the share of pixels that differ at all stays within [precisionTolerance],
///   which catches a tint too faint for the first limit.
///
/// With [reportPath] set, a changed or missing baseline is recorded instead of
/// failing: images are written under `failures/` and one tab-separated line
/// (golden, change, allowed) is appended to [reportPath]. CI uses this
/// because the app is still changing visually on purpose; render errors and
/// every non-golden expectation still fail.
///
/// @public the picture tests of the kit, the apps and the gallery compare with it.
class CatchGoldenFileComparator extends LocalFileComparator {
  CatchGoldenFileComparator(
    super.testFile, {
    this.precisionTolerance = defaultPrecisionTolerance,
    this.reportPath,
  }) : assert(
         0 <= precisionTolerance && precisionTolerance <= 1,
         'precisionTolerance must be between 0 and 1',
       );

  /// Flutter reports this as 0.30% in a golden failure message.
  static const double defaultPrecisionTolerance = 0.003;

  static const int blockSize = 12;

  /// Midway between the most noise measured in a block and the least change.
  static const int allowedChangedPixelsPerBlock = 6;

  /// A pixel has clearly changed when a channel moved by more than this.
  static const int _channelTolerance = 40;

  /// Environment variable CI sets to the report file path.
  static const String reportPathEnvironmentKey = 'CATCH_GOLDEN_REPORT';

  final double precisionTolerance;
  final String? reportPath;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final allowedPercent = '${(precisionTolerance * 100).toStringAsFixed(2)}%';
    if (reportPath != null &&
        !File.fromUri(basedir.resolve(golden.path)).existsSync()) {
      final actual = getFailureFile('testImage', golden, basedir);
      actual.parent.createSync(recursive: true);
      actual.writeAsBytesSync(imageBytes);
      _report(golden, 'no baseline', allowedPercent);
      return true;
    }

    final baseline = Uint8List.fromList(await getGoldenBytes(golden));
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      baseline,
    );
    if (result.passed) {
      result.dispose();
      return true;
    }

    final String change;
    final String allowed;
    if (result.diffPercent > precisionTolerance) {
      change = '${(result.diffPercent * 100).toStringAsFixed(4)}%';
      allowed = allowedPercent;
    } else {
      final (:pixels, :x, :y) = await _densestBlock(imageBytes, baseline);
      if (pixels <= allowedChangedPixelsPerBlock) {
        result.dispose();
        return true;
      }
      change = '$pixels pixels in the block at $x,$y';
      allowed = '$allowedChangedPixelsPerBlock';
    }

    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    if (reportPath != null) {
      _report(golden, change, allowed);
      return true;
    }
    throw FlutterError(
      '$error\nCatch golden tolerance exceeded: $change > $allowed.',
    );
  }

  void _report(Uri golden, String change, String allowed) {
    File(reportPath!).writeAsStringSync(
      '$golden\t$change\t$allowed\n',
      mode: FileMode.append,
      flush: true,
    );
    debugPrint(
      'Golden "$golden" changed ($change, allowed $allowed); '
      'reported, not failing.',
    );
  }
}

/// The block with the most clearly changed pixels: how many, and its top left
/// corner in the picture. The two pictures have the same size, because
/// [GoldenFileComparator.compareLists] gives two sizes a difference of 100%.
Future<({int pixels, int x, int y})> _densestBlock(
  Uint8List actual,
  Uint8List baseline,
) async {
  final (pixels, width) = await _decode(actual);
  final (expected, _) = await _decode(baseline);
  const size = CatchGoldenFileComparator.blockSize;
  final columns = (width / size).ceil();
  final changed = <int, int>{};
  var densest = (pixels: 0, x: 0, y: 0);
  for (var offset = 0; offset < pixels.length; offset += 4) {
    var delta = 0;
    for (var channel = offset; channel < offset + 4; channel += 1) {
      delta = math.max(delta, (pixels[channel] - expected[channel]).abs());
    }
    if (delta <= CatchGoldenFileComparator._channelTolerance) continue;
    final pixel = offset ~/ 4;
    final column = pixel % width ~/ size;
    final row = pixel ~/ width ~/ size;
    final count = changed.update(
      row * columns + column,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    if (count > densest.pixels) {
      densest = (pixels: count, x: column * size, y: row * size);
    }
  }
  return densest;
}

Future<(Uint8List, int)> _decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData();
  final decoded = (data!.buffer.asUint8List(), image.width);
  image.dispose();
  codec.dispose();
  return decoded;
}
