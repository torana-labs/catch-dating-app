import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_function_screen.dart';
import 'package:catch_host_app/programs/planner/program_household_screen.dart';
import 'package:catch_host_app/programs/planner/program_trips_screen.dart';
import 'package:catch_host_app/programs/program_trip_actions_controller.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/programs/planner_fixtures.dart';

// A planner write that finishes after its screen is gone must not touch the
// screen's WidgetRef (Riverpod throws once its ConsumerState is disposed),
// and the program refresh it owes still runs through the container.

const _id = plannerProgramId;

void main() {
  group('runHostProgramCommand', () {
    testWidgets('a write that lands after the screen closes still refreshes', (
      tester,
    ) async {
      final probe = await _Probe.start(tester);
      final write = Completer<Object?>();
      late Future<bool> result;
      await probe.show(
        _CommandButton(
          run: (_) => write.future,
          started: (future) => result = future,
        ),
      );
      await tester.tap(find.text('Run'));
      await tester.pump();

      await probe.close();
      write.complete(null);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(await result, isTrue);
      probe.expectProgramRefreshed();
    });

    testWidgets('a write that fails after the screen closes is logged', (
      tester,
    ) async {
      final probe = await _Probe.start(tester);
      final write = Completer<Object?>();
      late Future<bool> result;
      await probe.show(
        _CommandButton(
          run: (_) => write.future,
          started: (future) => result = future,
        ),
      );
      await tester.tap(find.text('Run'));
      await tester.pump();

      await probe.close();
      write.completeError(StateError('offline'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(await result, isFalse);
      expect(probe.logger.reasons, ['test command']);
      probe.expectProgramNotRefreshed();
    });
  });

  group('household', () {
    Future<_Probe> openAnswers(WidgetTester tester) async {
      final probe = await _Probe.start(tester);
      await probe.show(
        const HostProgramHouseholdScreen(programId: _id, householdId: 'mehra'),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-programme-member-kamla')),
      );
      await pumpFeatureUi(tester);
      await tester.tap(
        find.byKey(const ValueKey('host-programme-answer-sangeet-declined')),
      );
      await tester.pump();
      expect(probe.writes.rsvps, 1);
      return probe;
    }

    testWidgets('an answer saved after the screen closes still refreshes', (
      tester,
    ) async {
      final probe = await openAnswers(tester);
      await probe.close();
      probe.writes.rsvp.complete(
        const ProgramMutationResult(
          entityId: 'kamla',
          revision: 2,
          alreadyApplied: false,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      probe.expectProgramRefreshed();
    });

    testWidgets('an answer that fails after the screen closes is logged', (
      tester,
    ) async {
      final probe = await openAnswers(tester);
      await probe.close();
      probe.writes.rsvp.completeError(StateError('offline'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(probe.logger.reasons, ['record a guest answer']);
    });

    testWidgets('an archived program offers no Edit', (tester) async {
      final probe = await _Probe.start(tester, archived: true);
      await probe.show(
        const HostProgramHouseholdScreen(programId: _id, householdId: 'mehra'),
      );
      expect(
        find.byKey(const ValueKey('host-programme-member-kamla')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('host-program-household-edit')),
        findsNothing,
      );
      await probe.close();
    });

    testWidgets('Edit in the top bar opens the household', (tester) async {
      final probe = await _Probe.start(tester);
      await probe.show(
        const HostProgramHouseholdScreen(programId: _id, householdId: 'mehra'),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-program-household-edit')),
      );
      await pumpFeatureUi(tester);
      expect(find.byType(CatchSheet), findsOneWidget);
      await probe.close();
    });

    Future<_Probe> sendLink(WidgetTester tester) async {
      final probe = await _Probe.start(tester);
      await probe.show(
        const HostProgramHouseholdScreen(programId: _id, householdId: 'mehra'),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-programme-household-link')),
      );
      await tester.pump();
      expect(probe.writes.links, 1);
      return probe;
    }

    testWidgets('a link issued after the screen closes opens no share sheet', (
      tester,
    ) async {
      final probe = await sendLink(tester);
      await probe.close();
      probe.writes.link.complete((
        token: 'household-token',
        expiresAt: DateTime(2026, 12, 2),
      ));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(probe.shared, isEmpty);
      expect(probe.logger.reasons, isEmpty);
    });

    testWidgets('a link that fails after the screen closes is logged', (
      tester,
    ) async {
      final probe = await sendLink(tester);
      await probe.close();
      probe.writes.link.completeError(StateError('offline'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(probe.logger.reasons, ['send a household RSVP link']);
    });
  });

  testWidgets('a second change of who is invited waits for the first', (
    tester,
  ) async {
    final probe = await _Probe.start(tester);
    await probe.show(
      const HostProgramFunctionScreen(programId: _id, functionId: 'sangeet'),
    );
    Finder choice(String name) =>
        find.byKey(ValueKey('host-programme-invitation-$name'));
    bool chosen(String name) =>
        tester.widget<CatchChoiceRow>(choice(name)).selected;

    await tester.tap(choice('handPicked'));
    await tester.pump();
    expect(chosen('handPicked'), isTrue);
    await tester.tap(choice('everyone'));
    await tester.pump();
    expect(chosen('everyone'), isTrue);
    expect(probe.writes.invitations, hasLength(1));
    final (_, first, done) = probe.writes.invitations.single;

    done.complete(
      ProgramMutationResult(
        entityId: 'sangeet',
        revision: first + 1,
        alreadyApplied: false,
      ),
    );
    await pumpFeatureUi(tester);
    final (mode, revision, last) = probe.writes.invitations.last;
    expect((mode, revision), ('allGuests', first + 1));

    last.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    // The one that was saved holds, and the page says why the other is not.
    expect(chosen('handPicked'), isTrue);
    expect(find.byType(CatchNotice), findsOneWidget);
  });

  testWidgets('a change that waits still goes out once the page has closed', (
    tester,
  ) async {
    final probe = await _Probe.start(tester);
    await probe.show(
      const HostProgramFunctionScreen(programId: _id, functionId: 'sangeet'),
    );
    for (final name in const ['handPicked', 'everyone']) {
      await tester.tap(find.byKey(ValueKey('host-programme-invitation-$name')));
      await tester.pump();
    }
    await probe.close();
    probe.writes.invitations.single.$3.complete(
      const ProgramMutationResult(
        entityId: 'sangeet',
        revision: 9,
        alreadyApplied: false,
      ),
    );
    await tester.pump();
    final (mode, revision, last) = probe.writes.invitations.last;
    expect((mode, revision), ('allGuests', 9));
    last.completeError(StateError('offline'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(probe.logger.reasons, ['change who a programme function invites']);
  });

  testWidgets('while a function is canceled nobody can be invited, and why it '
      'failed stays', (tester) async {
    final probe = await _Probe.start(tester);
    await probe.show(
      const HostProgramFunctionScreen(programId: _id, functionId: 'sangeet'),
    );
    await tester.tap(
      find.byKey(const ValueKey('host-programme-function-cancel')),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Cancel it'));
    await tester.pump();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(probe.writes.cancels, 1);

    final choice = find.byKey(
      const ValueKey('host-programme-invitation-handPicked'),
    );
    await tester.tapAt(tester.getCenter(choice));
    await tester.pump();
    expect(probe.writes.invitations, isEmpty);
    expect(tester.widget<CatchChoiceRow>(choice).onTap, isNull);

    probe.writes.cancel.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
    await tester.tap(choice);
    await tester.pump();
    expect(probe.writes.invitations, hasLength(1));
    expect(find.byType(CatchNotice), findsOneWidget);
  });

  group('trips', () {
    testWidgets('an export that fails after the screen closes is logged', (
      tester,
    ) async {
      final probe = await _Probe.start(tester);
      await probe.show(const HostProgramTripsScreen(programId: _id));
      await tester.tap(find.byKey(const ValueKey('host-programme-trips-more')));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Export for the car companies'));
      await pumpFeatureUi(tester);
      expect(probe.writes.exports, 1);

      await probe.close();
      probe.writes.export.completeError(StateError('offline'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(probe.logger.reasons, ['export programme trips']);
    });

    testWidgets('a trip marked arrived after the screen closes still '
        'refreshes the ledger', (tester) async {
      final probe = await _Probe.start(tester);
      await probe.show(const HostProgramTripsScreen(programId: _id));
      await tester.tap(find.byKey(const ValueKey('host-programme-trip-T-045')));
      await pumpFeatureUi(tester);
      await tester.tap(
        find.byKey(const ValueKey('host-programme-trip-arrived')),
      );
      await pumpFeatureUi(tester);
      expect(probe.writes.arrivals, 1);

      await probe.close();
      probe.writes.arrival.complete(
        const ProgramMutationResult(
          entityId: 'T-045',
          revision: 2,
          alreadyApplied: false,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      probe.expectProgramRefreshed();
      expect(probe.readTrips(), greaterThan(probe.tripsBefore));
    });
  });
}

/// The container a test screen runs in: counted program reads kept
/// alive by listeners (so an invalidation shows as a rebuild once the
/// screen is gone), controlled writes and a recording logger.
class _Probe {
  _Probe._(this.tester);

  final WidgetTester tester;
  final writes = _Writes();
  final logger = _RecordingLogger();
  final shared = <String>[];
  late final ProviderContainer container;
  var _details = 0;
  var _guests = 0;
  var _trips = 0;
  var _detailsBefore = 0;
  var _guestsBefore = 0;
  var tripsBefore = 0;

  static Future<_Probe> start(
    WidgetTester tester, {
    bool archived = false,
  }) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final probe = _Probe._(tester);
    probe.container = ProviderContainer(
      overrides: [
        organizerProgramDetailProvider(_id).overrideWith((ref) async {
          probe._details++;
          return archived ? _archivedDetail : plannerDetail;
        }),
        programGuestListProvider(_id).overrideWith((ref) async {
          probe._guests++;
          return plannerGuests;
        }),
        programTripsStreamProvider(_id).overrideWith((ref) {
          probe._trips++;
          return Stream.value(plannerTrips);
        }),
        programWorkspaceControllerProvider.overrideWith(
          () => _Workspace(probe.writes),
        ),
        programTripActionsProvider.overrideWith(
          () => _TripActions(probe.writes),
        ),
        externalShareControllerProvider.overrideWithValue(
          ExternalShareController((params) async {
            probe.shared.add(params.text ?? '');
          }),
        ),
        errorLoggerProvider.overrideWithValue(probe.logger),
      ],
    );
    addTearDown(probe.container.dispose);
    for (final subscription in [
      probe.container.listen(organizerProgramDetailProvider(_id), (_, _) {}),
      probe.container.listen(programGuestListProvider(_id), (_, _) {}),
      probe.container.listen(programTripsStreamProvider(_id), (_, _) {}),
    ]) {
      addTearDown(subscription.close);
    }
    return probe;
  }

  Future<void> show(Widget home) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  /// Leaves the screen while its write is still in flight.
  Future<void> close() async {
    _detailsBefore = _readDetails();
    _guestsBefore = _readGuests();
    tripsBefore = readTrips();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SizedBox()),
    );
  }

  // Reading an invalidated provider rebuilds it; reading a clean one does not.
  int _readDetails() {
    container.read(organizerProgramDetailProvider(_id));
    return _details;
  }

  int _readGuests() {
    container.read(programGuestListProvider(_id));
    return _guests;
  }

  int readTrips() {
    container.read(programTripsStreamProvider(_id));
    return _trips;
  }

  void expectProgramRefreshed() {
    expect(_readDetails(), greaterThan(_detailsBefore));
    expect(_readGuests(), greaterThan(_guestsBefore));
  }

  void expectProgramNotRefreshed() {
    expect(_readDetails(), _detailsBefore);
    expect(_readGuests(), _guestsBefore);
  }
}

/// Writes the test completes by hand.
class _Writes {
  var rsvps = 0;
  var cancels = 0;
  var links = 0;
  var exports = 0;
  var arrivals = 0;
  final invitations = <(String, int, Completer<ProgramMutationResult>)>[];
  final rsvp = Completer<ProgramMutationResult>();
  final cancel = Completer<ProgramMutationResult>();
  final link = Completer<({String token, DateTime expiresAt})>();
  final export = Completer<void>();
  final arrival = Completer<ProgramMutationResult>();
}

class _Workspace extends ProgramWorkspaceController {
  _Workspace(this.writes);

  final _Writes writes;

  @override
  Future<ProgramMutationResult> recordFunctionRsvp({
    required String programId,
    required String functionId,
    required String guestId,
    required String rsvpStatus,
    int? partySize,
    bool allowUninvited = false,
  }) {
    writes.rsvps++;
    return writes.rsvp.future;
  }

  @override
  Future<ProgramMutationResult> upsertFunction({
    required String programId,
    required String name,
    required DateTime startsAt,
    required DateTime endsAt,
    required String venueName,
    String? functionId,
    int? expectedRevision,
    String? venueNotes,
    String? status,
    ProgramFunctionDetails? details,
  }) {
    writes.cancels++;
    return writes.cancel.future;
  }

  @override
  Future<ProgramMutationResult> applyFunctionInvitations({
    required String programId,
    required String functionId,
    required String invitationMode,
    required int expectedRevision,
    List<String>? selectedGuestIds,
  }) {
    final done = Completer<ProgramMutationResult>();
    writes.invitations.add((invitationMode, expectedRevision, done));
    return done.future;
  }

  @override
  Future<({String token, DateTime expiresAt})> issueHouseholdRsvpLink({
    required String programId,
    required String householdId,
  }) {
    writes.links++;
    return writes.link.future;
  }
}

class _TripActions extends ProgramTripActions {
  _TripActions(this.writes);

  final _Writes writes;

  @override
  Future<void> exportLedger({
    required String programId,
    required String programTitle,
    required String subject,
  }) {
    writes.exports++;
    return writes.export.future;
  }

  @override
  Future<ProgramMutationResult> markArrived({
    required String programId,
    required String tripId,
    required int expectedRevision,
    required String clientOperationId,
  }) {
    writes.arrivals++;
    return writes.arrival.future;
  }
}

class _RecordingLogger extends ErrorLogger {
  _RecordingLogger() : super.silent();

  final reasons = <String?>[];

  @override
  void logError(
    Object error,
    StackTrace? stackTrace, {
    bool fatal = false,
    String? reason,
  }) => reasons.add(reason);
}

/// A screen that runs one planner command when tapped.
class _CommandButton extends ConsumerStatefulWidget {
  const _CommandButton({required this.run, required this.started});

  final Future<Object?> Function(ProgramWorkspaceController controller) run;
  final ValueChanged<Future<bool>> started;

  @override
  ConsumerState<_CommandButton> createState() => _CommandButtonState();
}

class _CommandButtonState extends ConsumerState<_CommandButton> {
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => widget.started(
      runHostProgramCommand(
        context,
        programId: _id,
        reason: 'test command',
        onFailed: (_) {},
        run: widget.run,
      ),
    ),
    child: const Text('Run'),
  );
}

/// The same wedding, put away.
final _archivedDetail = OrganizerProgramDetail(
  program: OrganizerProgramSettings(
    programId: _id,
    organizerId: plannerOrganizerId,
    kind: plannerProgram.kind,
    title: plannerProgram.title,
    timezone: plannerProgram.timezone,
    status: ProgramStatus.archived,
    startsAt: plannerProgram.startsAt,
    endsAt: plannerProgram.endsAt,
    capabilities: const [],
    revision: plannerProgram.revision,
  ),
  functions: plannerFunctions,
  pickupPoints: plannerPickups,
  hotels: plannerHotels,
  counts: const {},
);
