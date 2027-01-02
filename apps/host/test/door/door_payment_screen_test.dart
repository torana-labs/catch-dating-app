import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/door/door_payment_controller.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/door_payment_repository.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui_captures/shared/door_capture.dart';

class _Payments extends Fake implements DoorPaymentRepository {
  final operationIds = <String>[];
  final attendeeIds = <String>[];
  Object? failure;
  var referenceLooksRight = true;

  @override
  Future<DoorPaymentReceipt> recordForEvent({
    required String eventId,
    required String attendeeId,
    required DoorPaymentEntry entry,
    required String clientOperationId,
  }) async {
    operationIds.add(clientOperationId);
    attendeeIds.add(attendeeId);
    if (failure case final failure?) throw failure;
    return DoorPaymentReceipt(
      paymentId: 'ap_1',
      alreadyRecorded: false,
      referenceLooksRight: referenceLooksRight,
    );
  }
}

class _Attendees extends Fake implements EventAttendeeRepository {
  _Attendees(this.refusals);

  /// What each try is refused for, in order; then they go through.
  final List<Object> refusals;
  final importKeys = <String>[];

  @override
  Future<EventAttendeeImportResult> importAttendees({
    required String eventId,
    required String importKey,
    required String fileName,
    required EventAttendeeImportFormat format,
    required List<EventAttendeeImportRow> rows,
  }) async {
    importKeys.add(importKey);
    final refusal = refusals.isEmpty ? null : refusals.removeAt(0);
    if (refusal != null && refusal is! EventAttendeeImportError) throw refusal;
    return EventAttendeeImportResult(
      importId: 'import-1',
      status: 'completed',
      rowCount: 1,
      createdCount: refusal == null ? 1 : 0,
      updatedCount: 0,
      skippedCount: 0,
      errors: [if (refusal is EventAttendeeImportError) refusal],
      replayed: false,
    );
  }
}

final _paidEvent = doorEvent.copyWith(priceInPaise: 49900);

Future<_Payments> _pump(
  WidgetTester tester, {
  DoorAccess access = const DoorAccess(),
  Size size = const Size(390, 1800),
  _Attendees? attendees,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final payments = _Payments();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData<String?>('host-1')),
        appConnectivityProvider.overrideWith(
          (ref) => Stream.value(const [ConnectivityResult.wifi]),
        ),
        hostAttendanceOutboxStoreProvider.overrideWithValue(
          CaptureHostAttendanceOutboxStore(),
        ),
        watchEventAttendeesProvider(
          doorEvent.id,
        ).overrideWith((ref) => Stream.value(doorAttendees)),
        watchEventParticipationsForEventProvider(
          doorEvent.id,
        ).overrideWith((ref) => Stream.value(doorParticipations)),
        hostEventRosterInsightsProvider(
          doorEvent.id,
        ).overrideWith((ref) => Stream.value(doorLabels)),
        watchEventProvider(
          doorEvent.id,
        ).overrideWith((ref) => Stream.value(_paidEvent)),
        doorPayeeProvider(
          organizerId: _paidEvent.organizerId,
          currency: _paidEvent.currency,
          eventName: _paidEvent.name,
        ).overrideWithValue(
          const DoorPayee(
            rail: CatalogTransferRail.upi,
            payee: 'riverside@okbank',
            payeeName: 'Riverside Runners',
            note: 'Harbor run',
          ),
        ),
        doorPaymentRepositoryProvider.overrideWithValue(payments),
        eventAttendeeRepositoryProvider.overrideWithValue(
          attendees ?? _Attendees([]),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: DoorScreen(
          eventId: doorEvent.id,
          initialEvent: _paidEvent,
          access: access,
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return payments;
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('door-payment-save')));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('tapping a guest records a payment, and sending again after a '
      'failure keeps the same id', (tester) async {
    final payments = await _pump(tester);
    expect(
      find.text('Tap a guest to record cash or a transfer.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Tara Menon'));
    await pumpFeatureUi(tester);
    payments.failure = StateError('offline');
    await _save(tester);
    payments.failure = null;
    await _save(tester);

    expect(payments.attendeeIds.toSet(), {'design-door-tm'});
    expect(payments.operationIds, hasLength(2));
    expect(payments.operationIds.toSet(), hasLength(1));
    expect(find.text('₹499 recorded for Tara Menon'), findsOneWidget);
  });

  testWidgets('a landscape tablet shows the guests beside the scanner', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1194, 834));

    expect(tester.takeException(), isNull);
    expect(find.text('Arjun Kulkarni').hitTestable(), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('door-scan')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('an unusual reference is recorded and asks for a check', (
    tester,
  ) async {
    final payments = await _pump(tester);
    payments.referenceLooksRight = false;
    await tester.tap(find.text('Rhea Kapoor'));
    await pumpFeatureUi(tester);
    await _save(tester);
    expect(find.textContaining('the reference looks unusual'), findsOneWidget);
  });

  testWidgets('a walk-in just added goes straight to their payment', (
    tester,
  ) async {
    final payments = await _pump(tester);
    await tester.tap(find.text('Add walk-in'));
    await pumpFeatureUi(tester);
    await tester.enterText(
      find
          .descendant(
            of: find.byType(CatchSheet),
            matching: find.byType(EditableText),
          )
          .first,
      'Tara Menon',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(CatchSheet),
        matching: find.byType(CatchButton),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Record payment'));
    await pumpFeatureUi(tester);
    await _save(tester);
    expect(payments.attendeeIds, ['design-door-tm']);
  });

  testWidgets('a walk-in who was refused keeps what was typed and says why', (
    tester,
  ) async {
    final attendees = _Attendees([
      const EventAttendeeImportError(
        rowId: 'manual',
        code: 'invalid-phone',
        message: '',
      ),
      StateError('no answer'),
    ]);
    await _pump(tester, attendees: attendees);
    final add = find.descendant(
      of: find.byType(CatchSheet),
      matching: find.byType(CatchButton),
    );
    await tester.tap(find.text('Add walk-in'));
    await pumpFeatureUi(tester);
    await tester.enterText(
      find
          .descendant(
            of: find.byType(CatchSheet),
            matching: find.byType(EditableText),
          )
          .first,
      'Asha Shah',
    );
    await tester.tap(add);
    await pumpFeatureUi(tester);
    expect(find.text('Asha Shah'), findsOneWidget);
    expect(
      find.textContaining('We can’t use this phone number'),
      findsOneWidget,
    );

    // An answer that never came keeps the key, so a guest who was added after
    // all isn't added twice.
    await tester.tap(add);
    await pumpFeatureUi(tester);
    await tester.tap(add);
    await pumpFeatureUi(tester);
    expect(attendees.importKeys.toSet(), hasLength(1));
    expect(find.byType(CatchSheet), findsNothing);
    expect(find.textContaining('Asha Shah'), findsOneWidget);
  });

  testWidgets('a manager can show where to pay; other door staff cannot', (
    tester,
  ) async {
    Future<void> openTransfer() async {
      await tester.tap(find.text('Tara Menon'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('UPI'));
      await pumpFeatureUi(tester);
    }

    final payee = find.text('UPI ID: riverside@okbank');
    await _pump(tester);
    await openTransfer();
    expect(payee, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, access: const DoorAccess(manage: false));
    await openTransfer();
    expect(payee, findsNothing);
  });

  testWidgets('staff who may not check guests in cannot record a payment', (
    tester,
  ) async {
    await _pump(tester, access: const DoorAccess(checkIn: false));
    expect(
      find.byKey(const ValueKey<String>('door-payment-hint')),
      findsNothing,
    );
    await tester.tap(find.text('Tara Menon'));
    await pumpFeatureUi(tester);
    expect(
      find.byKey(const ValueKey<String>('door-payment-sheet')),
      findsNothing,
    );
  });
}
