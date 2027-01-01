import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/data/program_projection_lifetime.dart';
import 'package:catch_programmes/data/program_snapshot_reader.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/staff_captures.dart';
import '../../support/programs/staff_fixtures.dart';

Finder _key(String value) => find.byKey(ValueKey<String>(value));

void main() {
  testWidgets('a car keeps its sheet until it is sent, and each goes with its '
      'own number plate', (tester) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <(String, String)>[];
    final roster = programArrivalsRosterViewProvider(
      staffProgramId,
      staffStationId,
    );
    Completer<ProgramReadView<ProgramArrivalsRoster>>? waiting;
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData('pooja')),
        programProjectionClockProvider.overrideWithValue(() => staffDayNow),
        programOperationsStateProvider(
          staffProgramId,
        ).overrideWithValue(const AsyncData(ProgramOperationsState())),
        programWorkEntryProvider(staffProgramId, null).overrideWithValue(
          AsyncData((
            value: staffAccess(),
            snapshotAt: null,
            snapshotExpiresAt: null,
          )),
        ),
        programVendorsStreamProvider(
          staffProgramId,
        ).overrideWithValue(const AsyncData(staffVendors)),
        programOperationsControllerProvider(
          staffProgramId,
          'pooja',
        ).overrideWith(() => _Operations(sent)),
        programTransportPlanViewProvider(
          staffProgramId,
          staffStationId,
        ).overrideWithValue(
          AsyncData((
            value: _readyPlan(),
            snapshotAt: null,
            snapshotExpiresAt: null,
          )),
        ),
        roster.overrideWith(
          (ref) async =>
              await waiting?.future ??
              (value: staffRoster(), snapshotAt: null, snapshotExpiresAt: null),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: hostStaffDispatchCapture(),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    // The roster is being read again, so sending a car takes a moment.
    waiting = Completer();
    container.invalidate(roster);
    await tester.pump();

    final cars = staffPlan().groups;
    Future<void> send(TransportGroupSuggestion car, String plate) async {
      await tester.tap(
        find.descendant(
          of: _key('staff-dispatch-car-${car.legIds.join('-')}'),
          matching: find.text('Send it'),
        ),
      );
      await tester.pump();
      await tester.enterText(
        find.descendant(
          of: _key('staff-dispatch-plate'),
          matching: find.byType(EditableText),
        ),
        plate,
      );
      await tester.pump();
      await tester.tap(_key('staff-dispatch-now'));
      await tester.pump();
    }

    await send(cars.first, 'RJ 27 TA 4471');
    await tester.tap(find.text('Close'));
    await tester.pump();
    expect(_key('staff-dispatch-sheet'), findsOneWidget);
    expect(sent, isEmpty);

    waiting.complete((
      value: staffRoster(),
      snapshotAt: null,
      snapshotExpiresAt: null,
    ));
    await pumpFeatureUi(tester);
    expect(_key('staff-dispatch-sheet'), findsNothing);
    await send(cars.last, 'RJ 27 CB 0912');
    await pumpFeatureUi(tester);
    expect(sent, [
      (cars.first.legIds.join('-'), 'RJ 27 TA 4471'),
      (cars.last.legIds.join('-'), 'RJ 27 CB 0912'),
    ]);
  });
}

/// The fixture's plan with everyone out at the curb.
ProgramTransportPlan _readyPlan() => ProgramTransportPlan(
  programId: staffProgramId,
  accessExpiresAt: null,
  pickupPointId: staffStationId,
  generatedAt: staffPlan().generatedAt,
  unassigned: const [],
  groups: [
    for (final car in staffPlan().groups)
      TransportGroupSuggestion(
        legIds: car.legIds,
        partyIds: car.partyIds,
        // The one hotel this dispatcher may send to.
        destinationHotelId: staffHotelId,
        destinationLabel: car.destinationLabel,
        readiness: TransportGroupReadiness.ready,
        vehicleClassId: car.vehicleClassId,
        vehicleClassLabel: car.vehicleClassLabel,
        passengers: car.passengers,
        luggageUnits: car.luggageUnits,
        earliestCurbAt: car.earliestCurbAt,
        latestCurbAt: car.latestCurbAt,
        dispatchBy: car.dispatchBy,
        waitOverdue: car.waitOverdue,
      ),
  ],
);

class _Operations extends ProgramOperationsController {
  _Operations(this.sent);

  final List<(String, String)> sent;

  @override
  Future<ProgramOperationsState> build(
    String programId,
    String accountId,
  ) async => const ProgramOperationsState();

  @override
  Future<bool> dispatch({
    required ProgramArrivalsRoster roster,
    required String pickupPointId,
    required String vehicleClassId,
    required String plateDisplay,
    required List<String> legIds,
    String? destinationHotelId,
    String? destinationLabel,
    String? vendorId,
  }) async {
    sent.add((legIds.join('-'), plateDisplay));
    return true;
  }
}
