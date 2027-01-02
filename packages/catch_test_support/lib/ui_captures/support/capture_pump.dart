import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/support/capture_app_frame.dart';
import 'package:catch_test_support/ui_captures/support/capture_asset_bundle.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_fragment.dart';
import 'package:catch_test_support/ui_captures/support/capture_health.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class CaptureTheme {
  const CaptureTheme(this.name, this.brightness);

  final String name;
  final Brightness brightness;

  static const light = CaptureTheme('light', Brightness.light);
  static const dark = CaptureTheme('dark', Brightness.dark);
  static const all = <CaptureTheme>[light, dark];
}

class CaptureArtifact {
  const CaptureArtifact({
    required this.id,
    required this.theme,
    required this.file,
  });

  final String id;
  final CaptureTheme theme;
  final File file;
}

enum CaptureOutputLayout {
  captureFirst,
  themeFirst;

  static CaptureOutputLayout fromName(String name) => switch (name) {
    'capture-first' || '' => CaptureOutputLayout.captureFirst,
    'theme-first' => CaptureOutputLayout.themeFirst,
    _ => throw ArgumentError.value(
      name,
      'name',
      'Unknown capture output layout.',
    ),
  };
}

/// Makes the engine lay out every text afresh.
///
/// It keeps the last few hundred texts it laid out, and draws one it has
/// already seen from there, up to half a pixel off from where a first drawing
/// puts it. A picture then depends on which captures the same process drew
/// before. The engine drops those texts whenever a font is registered; these
/// bytes are no font, so nothing is added.
@visibleForTesting
Future<void> forgetDrawnText() =>
    ui.loadFontFromList(Uint8List(1), fontFamily: 'capture-forget-text');

/// Draws one capture and writes its PNGs. With [refuseErrorStates], a screen
/// that shows one of the app's error states fails instead of being written;
/// [onHealth] hears what is wrong with the picture and lets it be written.
Future<List<CaptureArtifact>> captureCatchWidget(
  WidgetTester tester, {
  required String id,
  required WidgetBuilder builder,
  required Directory outputDirectory,
  Future<void> Function(WidgetTester tester)? drive,
  Future<void> Function(WidgetTester tester)? cleanup,
  CaptureDevice device = CaptureDevice.reviewPhone,
  CaptureFragment? fragment,
  double pixelRatio = 1.0,
  double textScale = 1.0,
  bool disableAnimations = false,
  bool includeOverlays = false,
  CaptureOutputLayout outputLayout = CaptureOutputLayout.captureFirst,
  List<CaptureTheme> themes = CaptureTheme.all,
  List<ImageProvider<Object>> precache = const <ImageProvider<Object>>[],
  Iterable providerOverrides = const [],
  bool refuseErrorStates = false,
  void Function(CaptureHealth health)? onHealth,
}) async {
  tester.view.devicePixelRatio = device.devicePixelRatio;
  tester.view.physicalSize = device.size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  final assetBundle = CaptureAssetBundle();
  if (precache.isNotEmpty) {
    // runAsync reports uncaught errors to the test binding and returns null.
    // Carry failures back explicitly so a failed required image stops export.
    Object? warmupError;
    StackTrace? warmupStack;
    await tester.runAsync(() async {
      try {
        for (final provider in precache) {
          await warmCaptureImage(provider, assetBundle);
        }
      } catch (error, stack) {
        warmupError = error;
        warmupStack = stack;
      }
    });
    if (warmupError != null) {
      Error.throwWithStackTrace(warmupError!, warmupStack!);
    }
  }

  final artifacts = <CaptureArtifact>[];

  // Tests draw a shadow as a hard edge; a phone draws it soft.
  debugDisableShadows = false;
  try {
    for (final theme in themes) {
      await tester.runAsync(forgetDrawnText);
      final boundaryKey = GlobalKey();
      final failures = CaptureFailureObserver();
      await tester.pumpWidget(
        _frame(
          assetBundle: assetBundle,
          boundaryKey: boundaryKey,
          brightness: theme.brightness,
          textScale: textScale,
          disableAnimations: disableAnimations,
          includeOverlays: includeOverlays,
          device: device,
          builder: builder,
          providerOverrides: providerOverrides,
          observer: failures,
        ),
      );
      await _pumpCaptureFrame(tester);
      if (includeOverlays) {
        await pumpFeatureUi(tester);
      }
      if (drive != null) {
        await drive(tester);
        await _pumpCaptureFrame(tester);
      }

      if (refuseErrorStates) {
        expectNoErrorState(tester, id: id, observer: failures);
      }
      onHealth?.call((
        error: shownErrorState(tester, failures),
        cutOff:
            !includeOverlays &&
            !(ModalRoute.isCurrentOf(boundaryKey.currentContext!) ?? true),
      ));

      final crop = fragment == null
          ? null
          : await _fragmentRect(tester, boundaryKey, fragment);
      final file = _captureFile(
        outputDirectory: outputDirectory,
        id: id,
        theme: theme,
        layout: outputLayout,
      );
      await tester.runAsync(
        () => _writeBoundaryPng(
          boundaryKey,
          file,
          pixelRatio: pixelRatio,
          crop: crop,
        ),
      );
      artifacts.add(CaptureArtifact(id: id, theme: theme, file: file));
      if (cleanup != null) {
        await cleanup(tester);
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
      }
    }
  } finally {
    // The test binding checks this before any tear-down runs.
    debugDisableShadows = true;
  }

  await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
  return artifacts;
}

File _captureFile({
  required Directory outputDirectory,
  required String id,
  required CaptureTheme theme,
  required CaptureOutputLayout layout,
}) {
  return switch (layout) {
    CaptureOutputLayout.captureFirst => File(
      '${outputDirectory.path}/$id/${theme.name}.png',
    ),
    CaptureOutputLayout.themeFirst => File(
      '${outputDirectory.path}/${theme.name}/$id.png',
    ),
  };
}

Future<void> _pumpCaptureFrame(WidgetTester tester) async {
  await tester.pump();
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 250));
  // MaterialApp's theme transition can finish on the same frame that a nested
  // implicit surface animation receives its final dark-theme target. Give that
  // second-order animation one bounded beat so dark captures record the settled
  // token colors instead of a light/dark midpoint.
  await pumpFeatureUiFor(tester, CatchMotion.base);
  await _matchStatusBarToScreen(tester);
}

/// The fragment's box on the captured screen, in points, with its padding.
/// A widget below the fold is scrolled into view first (only as far as it
/// takes, so a visible widget stays put); one that still is not wholly on
/// the screen fails the capture rather than cutting out half a widget.
Future<Rect> _fragmentRect(
  WidgetTester tester,
  GlobalKey boundaryKey,
  CaptureFragment fragment,
) async {
  final finder = fragment.find();
  expect(finder, findsOneWidget, reason: 'A fragment cuts out one widget.');
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
  );
  await _pumpCaptureFrame(tester);
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final box = tester.renderObject<RenderBox>(finder);
  final screen = Offset.zero & boundary.size;
  final widget = box.localToGlobal(Offset.zero, ancestor: boundary) & box.size;
  if (widget.isEmpty || widget.intersect(screen).size != widget.size) {
    throw StateError(
      'The fragment ${widget.toString()} is not wholly on the screen $screen.',
    );
  }
  return fragment.padding.inflateRect(widget).intersect(screen);
}

Future<void> _writeBoundaryPng(
  GlobalKey key,
  File file, {
  required double pixelRatio,
  Rect? crop,
}) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  var image = await boundary.toImage(pixelRatio: pixelRatio);
  if (crop != null) {
    final screen = Size(image.width.toDouble(), image.height.toDouble());
    final source = _cropSource(crop, pixelRatio, screen);
    image = await _cropImage(image, source);
    await _writeFragmentRect(file, source, screen);
  }
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();

  if (bytes == null) {
    throw StateError('Failed to encode ${file.path} as PNG.');
  }

  await file.create(recursive: true);
  await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
}

/// [crop] (in points) in [screen] pixels, rounded out to whole pixels.
Rect _cropSource(Rect crop, double pixelRatio, Size screen) => Rect.fromLTRB(
  (crop.left * pixelRatio).floorToDouble(),
  (crop.top * pixelRatio).floorToDouble(),
  (crop.right * pixelRatio).ceilToDouble().clamp(0, screen.width),
  (crop.bottom * pixelRatio).ceilToDouble().clamp(0, screen.height),
);

/// Cuts [source] (in pixels) out of [image].
Future<ui.Image> _cropImage(ui.Image image, Rect source) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    image,
    source,
    Offset.zero & source.size,
    Paint()..filterQuality = FilterQuality.none,
  );
  final picture = recorder.endRecording();
  final cropped = await picture.toImage(
    source.width.toInt(),
    source.height.toInt(),
  );
  picture.dispose();
  image.dispose();
  return cropped;
}

/// Writes where the cut-out sits on its screen, as shares of the screen
/// (0 to 1), beside the PNG (`light.png` gets `light.fragment.json`). The
/// exporter records it in the capture's provenance, and the website lays the
/// cut-out over that spot of the screen.
Future<void> _writeFragmentRect(File png, Rect source, Size screen) async {
  double share(double value, double side) =>
      double.parse((value / side).toStringAsFixed(5));
  final rect = <String, double>{
    'x': share(source.left, screen.width),
    'y': share(source.top, screen.height),
    'width': share(source.width, screen.width),
    'height': share(source.height, screen.height),
  };
  final file = File(png.path.replaceFirst(RegExp(r'\.png$'), '.fragment.json'));
  await file.create(recursive: true);
  await file.writeAsString('${jsonEncode(rect)}\n', flush: true);
}

Widget _frame({
  required CaptureAssetBundle assetBundle,
  required GlobalKey boundaryKey,
  required Brightness brightness,
  required double textScale,
  required bool disableAnimations,
  required bool includeOverlays,
  required CaptureDevice device,
  required WidgetBuilder builder,
  required Iterable providerOverrides,
  required ProviderObserver observer,
}) {
  final app = ProviderScope(
    // A capture drawn again, such as a tall page at its full height, starts
    // over: what its driver did the first time would still be in place.
    key: ObjectKey(observer),
    observers: [observer, FailedReadRecorder()],
    // The app retries a failed read for about a second. A capture shows what
    // is on screen after that, not the loader before it.
    retry: noAutomaticRetry,
    overrides: [...providerOverrides],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _captureTheme(AppTheme.light),
      darkTheme: _captureTheme(AppTheme.dark),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      // The same bridge the app root mounts, so a capture of a package that
      // still opens SDK Material dialogs draws them as the app does.
      builder: MaterialSdkBridge.builder(
        includeOverlays
            ? (context, child) => MediaQuery(
                data: _captureMediaQuery(
                  MediaQuery.of(context),
                  brightness: brightness,
                  device: device,
                  textScale: textScale,
                  disableAnimations: disableAnimations,
                ),
                child: _withStatusBar(
                  device,
                  brightness,
                  CaptureAppFrame(child: child ?? const SizedBox.shrink()),
                ),
              )
            : null,
      ),
      home: includeOverlays
          ? _captureScaffold(builder)
          : RepaintBoundary(
              key: boundaryKey,
              child: Builder(
                builder: (context) => MediaQuery(
                  data: _captureMediaQuery(
                    MediaQuery.of(context),
                    brightness: brightness,
                    device: device,
                    textScale: textScale,
                    disableAnimations: disableAnimations,
                  ),
                  child: _withStatusBar(
                    device,
                    brightness,
                    CaptureAppFrame(child: _captureScaffold(builder)),
                  ),
                ),
              ),
            ),
    ),
  );

  final bundledApp = DefaultAssetBundle(bundle: assetBundle, child: app);
  return includeOverlays
      ? RepaintBoundary(key: boundaryKey, child: bundledApp)
      : bundledApp;
}

/// Lays a clean status bar over the top safe area for devices that show one,
/// so marketing captures read as a phone screen rather than a blank inset.
/// The bar starts in the theme's colour; once the screen settles,
/// [_matchStatusBarToScreen] picks white or black from what sits under it.
Widget _withStatusBar(CaptureDevice device, Brightness brightness, Widget app) {
  if (!device.showsStatusBar || device.safeArea.top <= 0) return app;
  return CaptureStatusBarFrame(
    height: device.safeArea.top,
    themeBrightness: brightness,
    child: app,
  );
}

/// The screen with the status bar drawn over its top [height] points.
class CaptureStatusBarFrame extends StatefulWidget {
  const CaptureStatusBarFrame({
    super.key,
    required this.height,
    required this.themeBrightness,
    required this.child,
  });

  final double height;
  final Brightness themeBrightness;
  final Widget child;

  @override
  State<CaptureStatusBarFrame> createState() => _CaptureStatusBarFrameState();
}

class _CaptureStatusBarFrameState extends State<CaptureStatusBarFrame> {
  final _screenKey = GlobalKey();
  bool? _lightText;

  RenderRepaintBoundary get _screen =>
      _screenKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;

  void _setLightText(bool lightText) {
    if (_lightText != lightText) setState(() => _lightText = lightText);
  }

  @override
  Widget build(BuildContext context) {
    final lightText = _lightText ?? widget.themeBrightness == Brightness.dark;
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        Positioned.fill(
          child: RepaintBoundary(key: _screenKey, child: widget.child),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: widget.height,
          child: CaptureStatusBar(
            color: lightText
                ? const Color(0xFFFFFFFF)
                : const Color(0xFF000000),
          ),
        ),
      ],
    );
  }
}

/// Picks the status bar colour the way a phone does. First the
/// [SystemUiOverlayStyle] an app bar or screen annotates at the top of the
/// screen, which is what Flutter itself reads to style the real status bar.
/// Without one, the mean luminance of the pixels under the bar decides.
Future<void> _matchStatusBarToScreen(WidgetTester tester) async {
  final frames = find.byType(CaptureStatusBarFrame);
  if (frames.evaluate().isEmpty) return;
  final state = tester.state<_CaptureStatusBarFrameState>(frames);
  final screen = state._screen;
  var lightText = captureStatusBarLightTextFromStyle(_topOverlayStyle(screen));
  if (lightText == null) {
    final luminance = await tester.runAsync(
      () => _meanLuminance(screen, state.widget.height),
    );
    if (luminance == null) {
      throw StateError('Could not read the pixels under the status bar.');
    }
    lightText = captureStatusBarLightTextOn(luminance);
  }
  state._setLightText(lightText);
  await tester.pump();
}

/// The overlay style annotated where the status bar meets the screen, as
/// RenderView reads it: the top centre, one point down.
SystemUiOverlayStyle? _topOverlayStyle(RenderRepaintBoundary screen) {
  final layer = screen.debugLayer;
  if (layer is! OffsetLayer) return null;
  return layer.find<SystemUiOverlayStyle>(
    layer.offset + Offset(screen.size.width / 2, 1),
  );
}

/// Whether [style] asks for white status bar text: iOS reads the bar's
/// background brightness, Android the icons' own brightness. Null when the
/// style says neither.
bool? captureStatusBarLightTextFromStyle(SystemUiOverlayStyle? style) {
  if (style == null) return null;
  if (style.statusBarBrightness != null) {
    return style.statusBarBrightness == Brightness.dark;
  }
  if (style.statusBarIconBrightness != null) {
    return style.statusBarIconBrightness == Brightness.light;
  }
  return null;
}

/// White text reads better than black below this relative luminance: the
/// point where both have the same WCAG contrast against the background.
const captureStatusBarLuminanceCrossover = 0.179;

/// Whether white text reads better than black on a background of [luminance].
bool captureStatusBarLightTextOn(double luminance) =>
    luminance < captureStatusBarLuminanceCrossover;

/// The mean relative luminance of [screen]'s top [height] points.
Future<double> _meanLuminance(
  RenderRepaintBoundary screen,
  double height,
) async {
  final image = await screen.toImage();
  try {
    final rows = height.ceil().clamp(1, image.height);
    final bytes = await image.toByteData();
    if (bytes == null) throw StateError('Failed to read the screen pixels.');
    var total = 0.0;
    for (var offset = 0; offset < rows * image.width * 4; offset += 4) {
      total +=
          0.2126 * _linear(bytes.getUint8(offset)) +
          0.7152 * _linear(bytes.getUint8(offset + 1)) +
          0.0722 * _linear(bytes.getUint8(offset + 2));
    }
    return total / (rows * image.width);
  } finally {
    image.dispose();
  }
}

double _linear(int channel) {
  final value = channel / 255;
  return value <= 0.04045
      ? value / 12.92
      : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
}

/// 9:41 with full signal, Wi-Fi and battery, in the layout the web captures'
/// Safari screen uses (tool/marketing/lib/web_capture_screen.mjs): the time
/// centred in the leading 138pt, the icons centred in the trailing 138pt.
class CaptureStatusBar extends StatelessWidget {
  const CaptureStatusBar({super.key, required this.color});

  static const time = '9:41';

  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Semantics(
        excludeSemantics: true,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 19),
            child: SizedBox(
              height: 22,
              child: Row(
                children: [
                  SizedBox(
                    width: 138,
                    child: Center(
                      child: Text(
                        time,
                        textDirection: TextDirection.ltr,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: color,
                          fontFamily: CatchFonts.functionFamilyForPlatform(
                            defaultTargetPlatform,
                          ),
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          height: 1.25,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 138,
                    child: Center(
                      child: CustomPaint(
                        size: const Size(73, 13),
                        painter: _StatusIconsPainter(color),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Signal (18x12), Wi-Fi (16x12) and battery (27x13), 6pt apart.
class _StatusIconsPainter extends CustomPainter {
  const _StatusIconsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    // Signal: four rising bars, all lit.
    const bars = [(0.0, 8.0), (5.0, 5.5), (10.0, 3.0), (15.0, 0.0)];
    for (final (x, top) in bars) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, top + 0.5, x + 3, 12.5, const Radius.circular(1)),
        fill,
      );
    }
    // Wi-Fi: three arcs and a dot, all lit.
    const wifiCentre = Offset(24 + 8, 12);
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    for (final radius in [10.0, 6.6]) {
      canvas.drawArc(
        Rect.fromCircle(center: wifiCentre, radius: radius),
        -2.36,
        1.57,
        false,
        arc,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(wifiCentre.dx, wifiCentre.dy)
        ..arcTo(
          Rect.fromCircle(center: wifiCentre, radius: 3.6),
          -2.36,
          1.57,
          false,
        )
        ..close(),
      fill,
    );
    // Battery: outline, full charge and the terminal nub.
    const left = 46.0;
    final faint = color.withValues(alpha: 0.4);
    canvas.drawRRect(
      RRect.fromLTRBR(
        left + 0.5,
        0.5,
        left + 23.5,
        12.5,
        const Radius.circular(3.8),
      ),
      Paint()
        ..color = faint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(left + 2, 2, left + 22, 11, const Radius.circular(2.5)),
      fill,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        left + 25,
        4.5,
        left + 26.4,
        8.5,
        const Radius.circular(0.7),
      ),
      Paint()..color = faint,
    );
  }

  @override
  bool shouldRepaint(_StatusIconsPainter oldDelegate) =>
      oldDelegate.color != color;
}

Widget _captureScaffold(WidgetBuilder builder) {
  return Builder(
    builder: (context) => Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Builder(builder: builder),
    ),
  );
}

ThemeData _captureTheme(ThemeData theme) {
  return theme.copyWith(
    textTheme: theme.textTheme.apply(
      fontFamily: CatchFonts.functionFamilyForPlatform(defaultTargetPlatform),
    ),
    primaryTextTheme: theme.primaryTextTheme.apply(
      fontFamily: CatchFonts.functionFamilyForPlatform(defaultTargetPlatform),
    ),
  );
}

MediaQueryData _captureMediaQuery(
  MediaQueryData data, {
  required Brightness brightness,
  required CaptureDevice device,
  required double textScale,
  required bool disableAnimations,
}) {
  // The phone's dark-mode setting, which a system CatchRoot follows.
  return data.copyWith(
    platformBrightness: brightness,
    padding: device.safeArea,
    viewPadding: device.safeArea,
    textScaler: TextScaler.linear(textScale),
    disableAnimations: disableAnimations,
  );
}
