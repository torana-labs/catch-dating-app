import 'dart:io';

import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_captures.dart';

/// Renders the planner capture fixtures to PNGs when PLANNER_CAPTURE_DIR
/// is set (`flutter test --dart-define=PLANNER_CAPTURE_DIR=<dir>`);
/// otherwise it only proves each fixture screen builds.
void main() {
  const directory = String.fromEnvironment('PLANNER_CAPTURE_DIR');
  const phone = CaptureDevice(id: 'planner-phone', size: Size(390, 1400));
  const desktop = CaptureDevice(
    id: 'planner-desktop',
    size: plannerDesktopSize,
  );
  final captures = <(String, WidgetBuilder, CaptureDevice)>[
    ('host_programme_phone', (_) => plannerProgramCapture(), phone),
    ('host_programme_function_phone', (_) => plannerFunctionCapture(), phone),
    ('host_programme_guests_phone', (_) => plannerGuestsCapture(), phone),
    ('host_programme_guests_desktop', (_) => plannerGuestsCapture(), desktop),
    ('host_programme_household_phone', (_) => plannerHouseholdCapture(), phone),
    ('host_programme_travel_phone', (_) => plannerTravelCapture(), phone),
    ('host_programme_team_phone', (_) => plannerTeamCapture(), phone),
    ('host_programme_rooms_desktop', (_) => plannerRoomsCapture(), desktop),
    ('host_programme_trips_desktop', (_) => plannerTripsCapture(), desktop),
    ('host_programme_create_phone', (_) => plannerCreateCapture(), phone),
    ('host_programme_messages_phone', (_) => plannerMessagesCapture(), phone),
    ('host_programme_message_phone', (_) => plannerMessageCapture(), phone),
    (
      'host_programme_reply_message_phone',
      (_) => plannerReplyMessageCapture(),
      phone,
    ),
    ('host_programme_departure_phone', (_) => plannerDepartureCapture(), phone),
    (
      'host_programme_live_board_phone',
      (_) => plannerLiveBoardCapture(),
      phone,
    ),
    (
      'host_programme_live_board_desktop',
      (_) => plannerLiveBoardCapture(),
      desktop,
    ),
    (
      'host_programme_id_tracker_desktop',
      (_) => plannerIdTrackerCapture(),
      desktop,
    ),
    (
      'host_programme_reconcile_desktop',
      (_) => plannerReconcileCapture(),
      desktop,
    ),
    ('host_programme_photos_phone', (_) => plannerPhotosCapture(), phone),
    ('host_programme_details_phone', (_) => plannerDetailsCapture(), phone),
    ('host_programme_branding_phone', (_) => plannerBrandingCapture(), phone),
    ('host_programme_inbox_desktop', (_) => plannerInboxCapture(), desktop),
    ('host_programme_inbox_phone', (_) => plannerInboxListCapture(), phone),
    ('host_programme_assistant_phone', (_) => plannerAssistantCapture(), phone),
  ];
  setUpAll(loadCatchTestFonts);
  for (final (id, builder, device) in captures) {
    testWidgets('$id renders', (tester) async {
      final output = directory.isEmpty
          ? Directory.systemTemp.createTempSync('planner-capture-')
          : Directory(directory);
      final artifacts = await captureCatchWidget(
        tester,
        id: id,
        builder: builder,
        outputDirectory: output,
        device: device,
        themes: const [CaptureTheme.light],
        providerOverrides: plannerCaptureOverrides(),
      );
      expect(artifacts.single.file.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
      if (directory.isEmpty) output.deleteSync(recursive: true);
    });
  }

  const smallPhone = CaptureDevice(
    id: 'planner-small-phone',
    size: Size(320, 1400),
  );
  for (final (id, builder, device) in captures) {
    if (device != phone) continue;
    testWidgets('$id fits a small phone at double text', (tester) async {
      final output = Directory.systemTemp.createTempSync('planner-capture-');
      addTearDown(() => output.deleteSync(recursive: true));
      await captureCatchWidget(
        tester,
        id: '${id}_small_large_text',
        builder: builder,
        outputDirectory: directory.isEmpty ? output : Directory(directory),
        device: smallPhone,
        textScale: 2,
        themes: const [CaptureTheme.light],
        providerOverrides: plannerCaptureOverrides(),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the phone inbox shows its title once', (tester) async {
    final output = Directory.systemTemp.createTempSync('planner-capture-');
    addTearDown(() => output.deleteSync(recursive: true));
    await captureCatchWidget(
      tester,
      id: 'host_programme_inbox_phone_title',
      builder: (_) => plannerInboxListCapture(),
      outputDirectory: output,
      device: phone,
      themes: const [CaptureTheme.light],
      providerOverrides: plannerCaptureOverrides(),
    );
    expect(find.text('Guest messages'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('host-programme-inbox-settings')),
      findsOneWidget,
    );
  });
}
