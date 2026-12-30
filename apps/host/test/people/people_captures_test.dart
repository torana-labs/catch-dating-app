import 'dart:io';

import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/people/people_captures.dart';

/// Renders the People capture fixtures to PNGs when PEOPLE_CAPTURE_DIR is
/// set (`flutter test --dart-define=PEOPLE_CAPTURE_DIR=<dir>`); otherwise it
/// only proves each fixture screen builds.
void main() {
  const directory = String.fromEnvironment('PEOPLE_CAPTURE_DIR');
  const phone = CaptureDevice(id: 'people-phone', size: Size(390, 1240));
  const desktop = CaptureDevice(
    id: 'people-desktop',
    size: hostPeopleDesktopSize,
  );
  // The whole person page, which is longer than a phone's screen, at the
  // usual text size and at the largest an iPhone offers.
  const tall = CaptureDevice(id: 'people-tall', size: Size(390, 2100));
  const largeText = CaptureDevice(
    id: 'people-large-text',
    size: Size(390, 4600),
  );
  const wideTall = CaptureDevice(id: 'people-wide', size: Size(1440, 1900));
  final captures = <(String, WidgetBuilder, CaptureDevice)>[
    ('host_people_phone', (_) => hostPeopleCapture(), phone),
    ('host_people_desktop', (_) => hostPeopleDesktopCapture(), desktop),
    ('host_person_wide', (_) => hostPeopleDesktopCapture(), wideTall),
    ('host_people_filter_sheet', (_) => hostPeopleFilterCapture(), phone),
    (
      'host_people_filter_combined',
      (_) => hostPeopleFilterCombinedCapture(),
      phone,
    ),
    (
      'host_people_filter_large_text',
      (_) => hostPeopleFilterCombinedCapture(),
      largeText,
    ),
    ('host_people_filtered', (_) => hostPeopleFilteredCapture(), phone),
    (
      'host_people_filtered_wide',
      (_) => hostPeopleFilteredWideCapture(),
      desktop,
    ),
    ('host_saved_group_filters', (_) => hostFilterGroupCapture(), phone),
    ('host_saved_group_large_text', (_) => hostFilterGroupCapture(), largeText),
    ('host_removed_people_sheet', (_) => hostRemovedPeopleCapture(), phone),
    ('host_compose_review_sheet', (_) => hostComposeReviewCapture(), phone),
    (
      'host_compose_refused_sheet',
      (_) => hostComposeReviewCapture(refused: true),
      phone,
    ),
    ('host_person_calls', (_) => hostPersonCallsCapture(), phone),
    ('host_person_phone', (_) => hostPersonCapture(), tall),
    ('host_person_large_text', (_) => hostPersonCapture(), largeText),
    ('host_person_notes', (_) => hostPersonNotesCapture(), tall),
    ('host_messages_phone', (_) => hostMessagesCapture(), phone),
    ('host_compose_phone', (_) => hostComposeCapture(), phone),
    ('host_automations_phone', (_) => hostAutomationsCapture(), phone),
    ('host_saved_group_phone', (_) => hostSavedGroupCapture(), phone),
  ];
  setUpAll(loadCatchTestFonts);
  for (final (id, builder, device) in captures) {
    testWidgets('$id renders', (tester) async {
      final output = directory.isEmpty
          ? Directory.systemTemp.createTempSync('people-capture-')
          : Directory(directory);
      final artifacts = await captureCatchWidget(
        tester,
        id: id,
        builder: builder,
        outputDirectory: output,
        device: device,
        textScale: device == largeText ? 3.1 : 1,
        themes: const [CaptureTheme.light],
        providerOverrides: hostPeopleCaptureOverrides(),
      );
      expect(artifacts.single.file.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
      if (directory.isEmpty) output.deleteSync(recursive: true);
    });
  }
}
