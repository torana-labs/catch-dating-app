import 'dart:io';

import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host_capture_catalog.dart';

void main() {
  testWidgets('captures response detail configurations', (tester) async {
    // The legacy response-detail captures retired with their screen; the
    // application route renders the system response screen.
    for (final id in ['host_application_detail']) {
      final entry = findScreenCapture(id);
      await captureCatchWidget(
        tester,
        id: id,
        builder: entry.builder,
        drive: id.endsWith('_notes')
            ? (tester) async {
                final note = find.byWidgetPredicate(
                  (widget) =>
                      widget is CatchTextField &&
                      widget.label == 'Private review note',
                );
                expect(find.text('Save review note'), findsNothing);
                await tester.ensureVisible(note);
                await tester.tap(note);
                await pumpFeatureUi(tester);
                expect(find.text('Save review note'), findsOneWidget);
              }
            : null,
        providerOverrides: entry.providerOverrides,
        device: CaptureDevice.iphone17Pro,
        includeOverlays: true,
        textScale: id.endsWith('large_text') ? 2 : 1,
        outputDirectory: _outputDirectory(),
      );
      expect(tester.takeException(), isNull);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

const _outputDirArg = String.fromEnvironment('CAPTURE_OUTPUT_DIR');

Directory _outputDirectory() => _outputDirArg.isEmpty
    ? repoDirectory('artifacts/response-detail-review/after')
    : Directory(_outputDirArg);
