import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_host_app/door/door_guest_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _guest = HostDoorGuest(
  attendeeId: 'dp',
  name: 'Dev Patel',
  status: HostDoorGuestStatus.checkedIn,
  paidMinor: 99800,
  paidCurrency: 'INR',
  partySize: 2,
);

Future<List<DoorGuestChoice?>> _open(
  WidgetTester tester, {
  HostDoorGuest guest = _guest,
  bool mayPay = true,
}) async {
  final choices = <DoorGuestChoice?>[];
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () async => choices.add(
              await showCatchBottomSheet<DoorGuestChoice>(
                context: context,
                builder: (_) => DoorGuestSheet(guest: guest, mayPay: mayPay),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await pumpFeatureUi(tester);
  return choices;
}

void main() {
  testWidgets('a guest who is in says what they paid, and can be undone', (
    tester,
  ) async {
    final choices = await _open(tester);
    expect(find.text('Dev Patel'), findsOneWidget);
    expect(find.text('₹998'), findsOneWidget);
    // Their places are in the line under the name, once.
    expect(find.textContaining('2 places'), findsOneWidget);
    await tester.tap(find.text('Undo check-in'));
    await pumpFeatureUi(tester);
    expect(choices, [DoorGuestChoice.undo]);
  });

  testWidgets('a payment is the first button, where this phone may take one', (
    tester,
  ) async {
    final choices = await _open(tester);
    await tester.tap(find.text('Record payment'));
    await pumpFeatureUi(tester);
    expect(choices, [DoorGuestChoice.pay]);

    await _open(tester, mayPay: false);
    expect(find.text('Record payment'), findsNothing);
    expect(find.text('Undo check-in'), findsOneWidget);
  });

  testWidgets('a check-in still on its way cannot be undone yet', (
    tester,
  ) async {
    final choices = await _open(
      tester,
      guest: const HostDoorGuest(
        attendeeId: 'dp',
        name: 'Dev Patel',
        status: HostDoorGuestStatus.checkedIn,
        syncing: true,
      ),
    );
    await tester.tap(find.text('Undo check-in'));
    await pumpFeatureUi(tester);
    expect(choices, isEmpty);
    expect(find.textContaining('not synced yet'), findsOneWidget);
  });
}
