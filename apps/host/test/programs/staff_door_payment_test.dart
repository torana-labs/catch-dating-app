import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/staff/staff_door_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_payments/data/door_payment_repository.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/programs/staff_captures.dart';
import '../support/programs/staff_fixtures.dart';
import '../ui_captures/shared/door_capture.dart' show hostTodayOrganizer;

const _organizerId = 'meher-shah';

class _Payments extends Fake implements DoorPaymentRepository {
  final door = <(String, String, int?)>[];
  final sent =
      <({String functionId, String guestId, DoorPaymentEntry entry})>[];

  @override
  Future<DoorPaymentReceipt> recordForProgram({
    required String programId,
    required String functionId,
    required String guestId,
    required DoorPaymentEntry entry,
    required String clientOperationId,
  }) async {
    sent.add((functionId: functionId, guestId: guestId, entry: entry));
    return const DoorPaymentReceipt(
      paymentId: 'ap_1',
      alreadyRecorded: false,
      referenceLooksRight: true,
    );
  }
}

/// The door, with the Shahs as [shah] has them. With [open] everyone is invited
/// and the Shahs never answered.
ProgramDoorView _view(
  ProgramFunctionAttendanceStatus? shah, {
  bool open = false,
}) {
  final view = staffDoorView();
  return ProgramDoorView(
    programId: view.programId,
    organizerId: _organizerId,
    functionId: view.functionId,
    serverTime: view.serverTime,
    accessExpiresAt: view.accessExpiresAt,
    function: !open
        ? view.function
        : ProgramDoorFunction(
            name: view.function.name,
            venueName: view.function.venueName,
            invitationMode: ProgramFunctionInvitationMode.allGuests,
            status: view.function.status,
            checkInEnabled: true,
            startsAt: view.function.startsAt,
            endsAt: view.function.endsAt,
            expectedCount: view.function.expectedCount,
            checkedInCount: view.function.checkedInCount,
          ),
    counts: view.counts,
    guests: [
      for (final guest in view.guests)
        if (guest.guestId == 'shah' && open)
          ProgramDoorGuest(
            guestId: guest.guestId,
            displayName: guest.displayName,
            invited: true,
            rsvpStatus: ProgramRsvpStatus.pending,
            attendanceStatus: ProgramFunctionAttendanceStatus.expected,
          )
        else
          guest.guestId == 'shah' && shah != null ? guest.at(shah) : guest,
    ],
    journal: view.journal,
  );
}

Future<_Payments> _pump(
  WidgetTester tester, {
  required String market,
  ProgramFunctionAttendanceStatus? shah,
  List<ProgramOperationOutboxEntry> refused = const [],
  bool open = false,
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final payments = _Payments();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('pooja')),
        isObviouslyOfflineProvider.overrideWithValue(false),
        programOperationsStateProvider(staffProgramId).overrideWithValue(
          AsyncData(
            ProgramOperationsState(
              outbox: ProgramOperationOutboxSummary(refused),
            ),
          ),
        ),
        programFunctionDoorViewWithSnapshotProvider(
          staffProgramId,
          staffSangeetId,
        ).overrideWithValue(
          AsyncData((
            value: _view(shah, open: open),
            snapshotAt: null,
            snapshotExpiresAt: null,
          )),
        ),
        watchOrganizerProvider(_organizerId).overrideWith(
          (ref) => Stream.value(
            hostTodayOrganizer.copyWith(
              id: _organizerId,
              locationMarketId: market,
            ),
          ),
        ),
        doorPaymentRepositoryProvider.overrideWithValue(payments),
        programOperationsControllerProvider(
          staffProgramId,
          'pooja',
        ).overrideWith(() => _Door(payments.door)),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: hostStaffDoorCapture(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return payments;
}

Future<void> _openWalkIn(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(CatchMetricPicker<StaffDoorFilter>),
      matching: find.textContaining('Walk-ins'),
    ),
  );
  await pumpFeatureUi(tester);
  await tester.tap(find.text('Sameer Gill'));
  await pumpFeatureUi(tester);
}

void main() {
  final record = find.byKey(const ValueKey<String>('staff-door-payment'));

  testWidgets("a walk-in's cash is recorded in the organizer's currency, and "
      'a second one warns first', (tester) async {
    final payments = await _pump(tester, market: 'np-p3-kathmandu');
    await _openWalkIn(tester);
    await tester.tap(record);
    await pumpFeatureUi(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('door-payment-amount')),
        matching: find.byType(EditableText),
      ),
      '500',
    );
    await tester.tap(find.byKey(const ValueKey<String>('door-payment-save')));
    await pumpFeatureUi(tester);

    expect(payments.sent.single.functionId, staffSangeetId);
    expect(payments.sent.single.guestId, 'walk');
    expect(payments.sent.single.entry.currency, 'NPR');
    expect(payments.sent.single.entry.amountMinor, 50000);

    await tester.tap(record);
    await pumpFeatureUi(tester);
    expect(
      find.byKey(const ValueKey<String>('door-payment-already')),
      findsOneWidget,
    );
  });

  testWidgets('an invited guest has no payment to record', (tester) async {
    await _pump(tester, market: 'np-p3-kathmandu');
    await tester.tap(find.text('Ananya Rao'));
    await pumpFeatureUi(tester);
    expect(
      find.byKey(const ValueKey<String>('staff-door-check-in')),
      findsOneWidget,
    );
    expect(record, findsNothing);
  });

  testWidgets('a place with no market offers no payment', (tester) async {
    await _pump(tester, market: 'nowhere');
    await _openWalkIn(tester);
    expect(
      find.byKey(const ValueKey<String>('staff-door-undo')),
      findsOneWidget,
    );
    expect(record, findsNothing);
  });

  testWidgets('more of a party that is in are added to it, with no second '
      'check-in', (tester) async {
    final payments = await _pump(tester, market: 'np-p3-kathmandu');
    await _openWalkIn(tester);
    await tester.tap(find.byTooltip('One more'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('staff-door-check-in')));
    await pumpFeatureUi(tester);
    expect(payments.door, [('walk', 'partySizeAdjust', 2)]);
    expect(
      find.byKey(const ValueKey<String>('staff-door-guest-sheet')),
      findsNothing,
    );
  });

  testWidgets('a party marked as not coming is checked in before its number '
      'changes', (tester) async {
    final payments = await _pump(
      tester,
      market: 'np-p3-kathmandu',
      shah: ProgramFunctionAttendanceStatus.noShow,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('staff-door-guest-shah')),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.byTooltip('One more'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('staff-door-check-in')));
    await pumpFeatureUi(tester);
    expect(payments.door, [
      ('shah', 'checkIn', null),
      ('shah', 'partySizeAdjust', 3),
    ]);
  });

  testWidgets('a change that was refused says so on the row, and why over the '
      'guest', (tester) async {
    final entry = ProgramOperationOutboxEntry.doorAction(
      programId: staffProgramId,
      functionId: staffSangeetId,
      guestId: 'shah',
      action: 'checkIn',
      clientOperationId: 'door_1',
      createdAt: staffNightNow,
    ).toJson();
    await _pump(
      tester,
      market: 'np-p3-kathmandu',
      refused: [
        ProgramOperationOutboxEntry.fromJson({
          ...entry,
          'status': 'needsReview',
          'lastErrorCode': 'door-check-in-closed',
        }),
      ],
    );
    const why = 'Check-in is closed for this function, so this wasn’t saved.';
    expect(find.text('Refused'), findsOneWidget);
    await tester.tap(find.text('Look at them'));
    await pumpFeatureUi(tester);
    expect(find.text('Check in'), findsWidgets);
    expect(find.textContaining('Shah'), findsWidgets);
    // Nobody's sheet opens at a closed door, so the reason is here too.
    expect(find.textContaining(why), findsOneWidget);
    await tester.tap(find.text('Done'));
    await pumpFeatureUi(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('staff-door-guest-shah')),
    );
    await pumpFeatureUi(tester);
    expect(find.text(why), findsOneWidget);
  });

  testWidgets('a guest who never answered can be added as a walk-in once the '
      'door refused them', (tester) async {
    final entry = ProgramOperationOutboxEntry.doorAction(
      programId: staffProgramId,
      functionId: staffSangeetId,
      guestId: 'shah',
      action: 'checkIn',
      clientOperationId: 'door_1',
      createdAt: staffNightNow,
    ).toJson();
    final payments = await _pump(
      tester,
      market: 'np-p3-kathmandu',
      open: true,
      refused: [
        ProgramOperationOutboxEntry.fromJson({
          ...entry,
          'status': 'needsReview',
          'lastErrorCode': 'door-not-saved',
        }),
      ],
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('staff-door-guest-shah')),
    );
    await pumpFeatureUi(tester);
    expect(find.textContaining('They never answered'), findsOneWidget);
    await tester.tap(find.byTooltip('One more'));
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>('staff-door-as-walk-in')),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey<String>('staff-walk-in-add')));
    await pumpFeatureUi(tester);
    expect(payments.door, [
      ('Ritu and Arvind Shah', 'walkIn', 2),
      ('door_1', 'dismissed', null),
    ]);
  });

  testWidgets('a change the phone gave up on offers no walk-in', (
    tester,
  ) async {
    final entry = ProgramOperationOutboxEntry.doorAction(
      programId: staffProgramId,
      functionId: staffSangeetId,
      guestId: 'shah',
      action: 'checkIn',
      clientOperationId: 'door_1',
      createdAt: staffNightNow,
    ).toJson();
    await _pump(
      tester,
      market: 'np-p3-kathmandu',
      open: true,
      refused: [
        ProgramOperationOutboxEntry.fromJson({
          ...entry,
          'status': 'needsReview',
          'lastErrorCode': 'operation-too-old',
        }),
      ],
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('staff-door-guest-shah')),
    );
    await pumpFeatureUi(tester);
    expect(
      find.byKey(const ValueKey<String>('staff-door-as-walk-in')),
      findsNothing,
    );
  });

  testWidgets('a refused check-in goes once its guest is in all the same', (
    tester,
  ) async {
    final entry = ProgramOperationOutboxEntry.doorAction(
      programId: staffProgramId,
      functionId: staffSangeetId,
      guestId: 'shah',
      action: 'checkIn',
      clientOperationId: 'door_1',
      createdAt: staffNightNow,
    ).toJson();
    final payments = await _pump(
      tester,
      market: 'np-p3-kathmandu',
      shah: ProgramFunctionAttendanceStatus.checkedIn,
      refused: [
        ProgramOperationOutboxEntry.fromJson({
          ...entry,
          'status': 'needsReview',
          'lastErrorCode': 'door-check-in-closed',
        }),
      ],
    );
    expect(payments.door, [('door_1', 'dismissed', null)]);
  });
}

class _Door extends ProgramOperationsController {
  _Door(this.recorded);

  final List<(String, String, int?)> recorded;

  @override
  Future<ProgramOperationsState> build(
    String programId,
    String accountId,
  ) async => const ProgramOperationsState();

  @override
  Future<bool> doorAction({
    required String functionId,
    required String guestId,
    required String action,
    int? partySize,
    String? note,
  }) async {
    recorded.add((guestId, action, partySize));
    return true;
  }

  @override
  Future<bool> walkIn({
    required String functionId,
    required String displayName,
    int? partySize,
    String? note,
  }) async {
    recorded.add((displayName, 'walkIn', partySize));
    return true;
  }

  @override
  Future<bool> dismissReview(
    String commandId, {
    bool keepsError = false,
  }) async {
    recorded.add((commandId, 'dismissed', null));
    return true;
  }
}
