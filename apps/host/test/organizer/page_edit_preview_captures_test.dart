import 'dart:io';

import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Draws the page editor to PNGs when PAGE_PREVIEW_CAPTURE_DIR is set;
/// otherwise it only proves it builds at each size.
void main() {
  const directory = String.fromEnvironment('PAGE_PREVIEW_CAPTURE_DIR');
  const phone = CaptureDevice(id: 'page-phone', size: Size(390, 900));
  const tablet = CaptureDevice(id: 'page-tablet', size: Size(1024, 900));
  const wide = CaptureDevice(id: 'page-wide', size: Size(1440, 1500));
  const large = CaptureDevice(id: 'page-large-text', size: Size(1440, 2600));
  final notes = [
    OrganizerNote(
      id: 'gate',
      text: 'We meet at the north gate this week.',
      pinned: true,
      createdAt: DateTime(2030, 6, 18),
    ),
    OrganizerNote(
      id: 'light',
      text: 'Bring a light. The jetty path is dark after seven.',
      pinned: false,
      createdAt: DateTime(2030, 6, 12),
    ),
  ];
  final organizer = HostOperationsFixtures.primaryOrganizer.copyWith(
    notes: notes,
  );
  setUpAll(() {
    CatchRoot.defaultRegister = CatchRegister.quiet;
    return loadCatchTestFonts();
  });
  tearDownAll(() => CatchRoot.defaultRegister = CatchRegister.app);
  for (final (id, device) in [
    ('organizer_page_preview_phone', phone),
    ('organizer_page_preview_tablet', tablet),
    ('organizer_page_preview_wide', wide),
    ('organizer_page_preview_large_text', large),
  ]) {
    testWidgets('$id renders', (tester) async {
      final output = directory.isEmpty
          ? Directory.systemTemp.createTempSync('page-preview-')
          : Directory(directory);
      final artifacts = await captureCatchWidget(
        tester,
        id: id,
        builder: (_) =>
            OrganizerPageEditScreen(initialOrganizerId: organizer.id),
        drive: (tester) async {
          await tester.enterText(
            find.byWidgetPredicate(
              (field) =>
                  field is EditableText &&
                  field.controller.text == organizer.name,
            ),
            'Sea Face Socials',
          );
          await tester.pump();
        },
        outputDirectory: output,
        device: device,
        textScale: device == large ? 3.1 : 1,
        themes: const [CaptureTheme.light],
        providerOverrides: [
          hostOrganizerScopeProvider(
            organizerId: organizer.id,
          ).overrideWithValue((
            scope: HostOrganizerScope(
              uid: HostOperationsFixtures.hostUid,
              organizer: organizer,
              organizers: [organizer],
            ),
            gap: null,
            error: null,
          )),
          organizerPagePreviewProvider(organizer.id).overrideWith(
            (ref) async => buildOrganizerPage(
              organizer,
              notes: notes,
              events:
                  HostOperationsFixtures.eventsByOrganizer[organizer.id] ??
                  const [],
            ),
          ),
          appClockProvider.overrideWithValue(
            AppClock.custom(() => DateTime(2030, 6, 20, 9)),
          ),
        ],
      );
      expect(artifacts.single.file.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
      if (directory.isEmpty) output.deleteSync(recursive: true);
    });
  }
}
