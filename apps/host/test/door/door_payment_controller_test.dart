import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_host_app/door/door_payment_controller.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<DoorPayee?> _read(
  LocalTransferMethod transfer, {
  String currency = 'INR',
}) async {
  final provider = doorPayeeProvider(
    organizerId: 'org-1',
    currency: currency,
    eventName: 'Harbor run',
  );
  final container = ProviderContainer.test(
    overrides: [
      managerEventSetupDefaultsViewProvider('org-1').overrideWith(
        (ref) => Stream.value(
          ManagerEventSetupDefaultsView(
            organizerId: 'org-1',
            sourceCoverage: ManagerEventSetupDefaultsCoverage.complete,
            collectionMethods: OrganizerCollectionMethods(
              localTransfer: transfer,
            ),
          ),
        ),
      ),
      watchOrganizerProvider('org-1').overrideWith(
        (ref) => Stream.value(
          buildOrganizer(id: 'org-1', name: 'Riverside Runners'),
        ),
      ),
    ],
  )..listen(provider, (_, _) {});
  await pumpEventQueue();
  return container.read(provider);
}

void main() {
  const upi = LocalTransferMethod(
    enabled: true,
    rail: 'upi',
    payee: 'riverside@okbank',
  );

  test('the door shows the saved UPI ID under the organizer name', () async {
    final payee = await _read(upi);
    expect(payee?.rail, CatalogTransferRail.upi);
    expect(payee?.payee, 'riverside@okbank');
    expect(payee?.payeeName, 'Riverside Runners');
    expect(payee?.note, 'Harbor run');
  });

  test('nothing is shown when it is off, missing or for other money', () async {
    expect(await _read(LocalTransferMethod.off), isNull);
    expect(
      await _read(
        const LocalTransferMethod(
          enabled: false,
          rail: 'upi',
          payee: 'riverside@okbank',
        ),
      ),
      isNull,
    );
    expect(await _read(upi, currency: 'AUD'), isNull);
    expect(await _read(upi, currency: 'USD'), isNull);
  });
}
