import 'package:catch_host_app/door/door_payment_sheet.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Taking a transfer at the door: the code the guest scans to pay.
final hostDoorPaymentQrCapture = ScreenCaptureEntry(
  id: 'host_door_payment_transfer_qr',
  routeIds: const <String>['hostEventRosterScreen'],
  device: CaptureDevice.claudePhone390,
  disableAnimations: true,
  includeOverlays: true,
  builder: (context) => const _DoorPayment(),
  drive: (tester) async {
    await tester.tap(find.byType(CatchButton));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('UPI'));
    await pumpFeatureUi(tester);
  },
  cleanup: (tester) async {
    Navigator.of(tester.element(find.byType(DoorPaymentSheet))).pop();
    await pumpFeatureUi(tester);
  },
);

class _DoorPayment extends StatelessWidget {
  const _DoorPayment();

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: Center(
      child: CatchButton(
        label: 'Record payment',
        onPressed: () => showDoorPaymentSheet(
          context,
          guestName: 'Tara Menon',
          currency: 'INR',
          suggestedMinor: 50000,
          payee: const DoorPayee(
            rail: CatalogTransferRail.upi,
            payee: 'lanternlane@example',
            payeeName: 'Lantern Lane Social',
            note: 'Harbour quiz',
          ),
          onRecord: (_) async => const DoorPaymentReceipt(
            paymentId: 'payment-1',
            alreadyRecorded: false,
            referenceLooksRight: true,
          ),
        ),
      ),
    ),
  );
}
