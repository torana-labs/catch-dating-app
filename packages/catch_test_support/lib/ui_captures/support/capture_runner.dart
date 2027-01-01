import 'dart:io';

import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _captureIdsArg = String.fromEnvironment('CAPTURE_IDS');
const _outputDirArg = String.fromEnvironment(
  'CAPTURE_OUTPUT_DIR',
  defaultValue: 'artifacts/ui-captures/review',
);
const _platformArg = String.fromEnvironment('CAPTURE_PLATFORM');
const _deviceIdArg = String.fromEnvironment('CAPTURE_DEVICE_ID');
const _textScaleArg = String.fromEnvironment('CAPTURE_TEXT_SCALE');
const _pixelRatioArg = String.fromEnvironment(
  'CAPTURE_DPR',
  defaultValue: '1.0',
);
const _outputLayoutArg = String.fromEnvironment(
  'CAPTURE_OUTPUT_LAYOUT',
  defaultValue: 'capture-first',
);

/// Renders each capture id named by CAPTURE_IDS (environment first, then the
/// dart-define, else [defaultIds]) with [findCapture], one test per id. Both
/// catalog halves' runner tests call this, so a capture renders the same way
/// from either half.
void runScreenCaptures(
  ScreenCaptureEntry Function(String id) findCapture, {
  required String defaultIds,
}) {
  // The environment wins over the dart-define, so solo renders of different
  // captures share one compiled test (identical defines) instead of
  // recompiling for each id.
  final captureIds =
      (Platform.environment['CAPTURE_IDS'] ??
              (_captureIdsArg.isEmpty ? defaultIds : _captureIdsArg))
          .split(',')
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toList(growable: false);
  // How far each page is scrolled before it is drawn; several draw it once at
  // each, named `<id>_at_<offset>`.
  final scrolls = [
    for (final offset in (Platform.environment['CAPTURE_SCROLL'] ?? '0').split(
      ',',
    ))
      double.parse(offset),
  ];
  final outputDirectory = _outputDirArg.startsWith('/')
      ? Directory(_outputDirArg)
      : repoDirectory(_outputDirArg);
  final textScaleOverride = double.tryParse(_textScaleArg);
  final pixelRatio = double.tryParse(_pixelRatioArg) ?? 1.0;
  final outputLayout = CaptureOutputLayout.fromName(_outputLayoutArg);

  final TestVariant<Object?> platformVariant = switch (_platformArg) {
    '' => const DefaultTestVariant(),
    'ios' => TargetPlatformVariant.only(TargetPlatform.iOS),
    'android' => TargetPlatformVariant.only(TargetPlatform.android),
    _ => throw ArgumentError.value(_platformArg, 'CAPTURE_PLATFORM'),
  };

  for (final (captureId, scroll) in [
    for (final id in captureIds)
      for (final scroll in scrolls) (id, scroll),
  ]) {
    final at = scroll == 0 ? '' : '_at_${scroll.round()}';
    testWidgets('captures $captureId$at', (tester) async {
      final entry = findCapture(captureId);
      final device = _deviceIdArg.isEmpty
          ? entry.device
          : CaptureDevice.fromId(_deviceIdArg);
      final artifacts = await captureCatchWidget(
        tester,
        id: '${entry.id}$at',
        builder: entry.builder,
        drive: scroll == 0
            ? entry.drive
            : (tester) async {
                await entry.drive?.call(tester);
                _pageScroll(tester).jumpTo(scroll);
                await pumpFeatureUiFor(
                  tester,
                  const Duration(milliseconds: 400),
                );
              },
        cleanup: entry.cleanup,
        device: device,
        fragment: entry.fragment,
        pixelRatio: pixelRatio,
        textScale: textScaleOverride ?? entry.textScale,
        disableAnimations: entry.disableAnimations,
        includeOverlays: entry.includeOverlays,
        outputLayout: outputLayout,
        outputDirectory: outputDirectory,
        precache: entry.precache,
        providerOverrides: entry.providerOverrides,
        // These pictures go on the public website.
        refuseErrorStates: entry.marketingFixtureKeys.isNotEmpty,
      );

      for (final artifact in artifacts) {
        expect(artifact.file.existsSync(), isTrue);
        expect(artifact.file.lengthSync(), greaterThan(0));
      }
    }, variant: platformVariant);
  }
}

/// One test for each of the marketing [captureIds]: it draws the capture as the
/// website's export does, in the light theme the website uses, and fails when
/// the screen shows one of the app's error states. The export refuses the same
/// pictures; this finds them on the change that broke the fixture.
///
/// [findCapture] is the one the export uses, so both draw the same screen.
void testMarketingCapturesShowNoErrors(
  Iterable<String> captureIds,
  ScreenCaptureEntry Function(String id) findCapture,
) {
  late final Directory output;
  setUpAll(() => output = Directory.systemTemp.createTempSync('captures-'));
  tearDownAll(() => output.deleteSync(recursive: true));

  for (final id in captureIds) {
    testWidgets('$id shows no error state', (tester) async {
      final entry = findCapture(id);
      expect(entry.marketingFixtureKeys, isNotEmpty);
      await captureCatchWidget(
        tester,
        id: entry.id,
        builder: entry.builder,
        drive: entry.drive,
        cleanup: entry.cleanup,
        device: entry.device,
        fragment: entry.fragment,
        textScale: entry.textScale,
        disableAnimations: entry.disableAnimations,
        includeOverlays: entry.includeOverlays,
        themes: const [CaptureTheme.light],
        outputDirectory: output,
        precache: entry.precache,
        providerOverrides: entry.providerOverrides,
        refuseErrorStates: true,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}

/// The scroll of the page on screen: the first vertical one that can move.
ScrollPosition _pageScroll(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .map((scrollable) => scrollable.position)
    .firstWhere(
      (position) =>
          position.axis == Axis.vertical && position.maxScrollExtent > 0,
      orElse: () => throw StateError('This page does not scroll.'),
    );
