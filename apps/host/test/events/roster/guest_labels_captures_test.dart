import 'dart:io';

import 'package:catch_host_app/door/door_body.dart';
import 'package:catch_host_app/events/event_guests_body.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/events/guest_labels_fixtures.dart';

Widget _guests() => CatchScreen(
  body: HostEventGuestsBody(
    state: labelledGuests(),
    list: HostEventGuestList.booked,
    onLabel: (_) {},
    onList: (_) {},
    onLetIn: (_) {},
    onOffer: (_) {},
    onGuest: (_) {},
    onMessageAll: () {},
    onDownload: () {},
    onRetry: () {},
  ),
);

DoorBody _doorBody() => DoorBody(
  state: labelledDoor(),
  onFilter: (_) {},
  onSearch: (_) {},
  onLabel: (_) {},
  onGuestAction: (_) {},
  onScan: () {},
  onRetrySync: () {},
  onDiscardRefused: () {},
);

/// Draws the labelled guest list and door to PNGs when
/// GUEST_LABELS_CAPTURE_DIR is set; otherwise it only proves they build at
/// each size.
void main() {
  const directory = String.fromEnvironment('GUEST_LABELS_CAPTURE_DIR');
  const phone = CaptureDevice(id: 'labels-phone', size: Size(390, 1100));
  const large = CaptureDevice(id: 'labels-large-text', size: Size(390, 3600));
  const wide = CaptureDevice(id: 'labels-wide', size: Size(1440, 900));
  setUpAll(loadCatchTestFonts);
  for (final (id, builder, device)
      in <(String, Widget Function(), CaptureDevice)>[
        ('guest_labels_phone', _guests, phone),
        ('guest_labels_large_text', _guests, large),
        ('guest_labels_wide', _guests, wide),
        ('door_labels_phone', () => CatchScreen(body: _doorBody()), phone),
        ('door_labels_large_text', () => CatchScreen(body: _doorBody()), large),
        ('door_labels_wide', () => CatchScreen.fixed(body: _doorBody()), wide),
      ]) {
    testWidgets('$id renders', (tester) async {
      final output = directory.isEmpty
          ? Directory.systemTemp.createTempSync('guest-labels-')
          : Directory(directory);
      final artifacts = await captureCatchWidget(
        tester,
        id: id,
        builder: (_) => builder(),
        outputDirectory: output,
        device: device,
        textScale: device == large ? 3.1 : 1,
        themes: const [CaptureTheme.light],
      );
      expect(artifacts.single.file.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
      if (directory.isEmpty) output.deleteSync(recursive: true);
    });
  }
}
