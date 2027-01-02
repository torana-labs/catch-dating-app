import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/command_journal_storage.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_programmes/data/program_operations_outbox.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operation_projection.dart';
import 'package:catch_test_support/programs/program_operations_fixture.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ProviderContainer container;
  late FakeProgramMutator mutator;
  late ProgramOperationOutboxStore journal;
  late String account;
  late bool offline;
  late ProviderSubscription<Object?> watched;
  late Future<CommandJournalStorage> Function() openStorage;
  final provider = programOperationsControllerProvider('program-1', 'acct');

  void update() => container.updateOverrides([
    uidProvider.overrideWithValue(AsyncData(account)),
    isObviouslyOfflineProvider.overrideWithValue(offline),
    programOperationsOutboxProvider.overrideWithValue(
      ProgramOperationsOutbox(journal, mutator),
    ),
  ]);

  setUp(() {
    account = 'acct';
    offline = true;
    final memory = MemoryCommandJournalStorage();
    openStorage = () async => memory;
    mutator = FakeProgramMutator();
    journal = createProgramOperationJournal(
      storage: () => openStorage(),
      currentAccountId: () => account,
    );
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWithValue(AsyncData(account)),
        isObviouslyOfflineProvider.overrideWithValue(offline),
        programOperationsOutboxProvider.overrideWithValue(
          ProgramOperationsOutbox(journal, mutator),
        ),
      ],
    );
    watched = container.listen(
      programOperationsStateProvider('program-1'),
      (_, _) {},
    );
    addTearDown(container.dispose);
  });

  test(
    'offline claim, ready and departure retain chained revision fences',
    () async {
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      final row = arrivalRow();
      expect(await controller.observe(row, 'claim'), isTrue);
      expect(await controller.observe(row, 'markReady'), isTrue);
      final saved = container.read(provider).requireValue.outbox;
      final projected = projectProgramArrival(row, saved);
      expect(projected.row.readiness, TravelLegReadiness.ready);
      expect(projected.row.claimedByMe, isTrue);
      expect(projected.row.revision, row.revision);
      expect(
        await controller.dispatch(
          roster: ProgramArrivalsRoster(
            accessExpiresAt: null,
            vehicleClasses: const [],
            programId: 'program-1',
            pickupPointId: 'pickup-1',
            generatedAt: DateTime.now(),
            rows: [row],
          ),
          pickupPointId: 'pickup-1',
          vehicleClassId: 'sedan',
          plateDisplay: 'DL 1 A 1234',
          legIds: [row.legId],
        ),
        isTrue,
      );
      final queue = container.read(provider).requireValue.outbox;
      expect(queue.pendingCount, 3);
      expect(projectProgramArrival(row, queue).blocked, isTrue);
      expect(await controller.observe(row, 'unclaim'), isFalse);
      expect(mutator.calls, isEmpty);
      offline = false;
      update();
      await container.pump();
      await waitUntil(
        () => container.read(provider).asData?.value.outbox.pendingCount == 0,
      );
      expect(mutator.calls.length, 3);
      expect(
        mutator.observationPredecessors.last?.clientOperationId,
        saved.entries.first.clientOperationId,
      );
      expect(
        mutator.lastFences.single.afterObservation?.clientOperationId,
        saved.entries.last.clientOperationId,
      );
      expect(mutator.lastFences.single.revision, 7);
    },
  );

  test(
    'a rejected departure stays visible and does not report acceptance',
    () async {
      offline = false;
      update();
      await container.read(provider.future);
      mutator.error = const ValidationException('conflict');
      final accepted = await container
          .read(provider.notifier)
          .dispatch(
            roster: ProgramArrivalsRoster(
              accessExpiresAt: null,
              vehicleClasses: const [],
              programId: 'program-1',
              pickupPointId: 'pickup-1',
              generatedAt: DateTime.now(),
              rows: [arrivalRow(readiness: TravelLegReadiness.ready)],
            ),
            pickupPointId: 'pickup-1',
            vehicleClassId: 'sedan',
            plateDisplay: 'DL 1 A 1234',
            legIds: ['leg-1'],
          );
      expect(accepted, isFalse);
      expect(container.read(provider).requireValue.outbox.needsReviewCount, 1);
      expect(
        container.read(provider).requireValue.error,
        isA<ValidationException>(),
      );
    },
  );

  test(
    'an unrelated conflict does not reject an accepted observation',
    () async {
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      await controller.observe(arrivalRow(legId: 'other'), 'claim');
      mutator
        ..error = const ValidationException('conflict')
        ..failOnce = true;
      // Keep the connectivity provider offline while explicitly syncing. A
      // separate auto-sync would consume the first failure before the new write.
      await controller.sync();
      expect(await controller.observe(arrivalRow(), 'claim'), isTrue);
      expect(container.read(provider).requireValue.outbox.needsReviewCount, 1);
    },
  );

  for (final (reason, code) in [
    (
      ProgramDoorRejectionReason.functionCheckInDisabled,
      'door-check-in-closed',
    ),
    (ProgramDoorRejectionReason.invalidTransition, 'door-not-saved'),
    // Somebody else checked them in first: they are in, as wanted.
    (ProgramDoorRejectionReason.alreadyCheckedIn, null),
  ]) {
    test('a door change the server refuses says why: ${reason.name}', () async {
      offline = false;
      update();
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      Future<bool> record(String action) => controller.doorAction(
        functionId: 'function-1',
        guestId: 'guest-1',
        action: action,
      );
      mutator.doorRefusal = reason;
      expect(await record('checkIn'), code == null);
      final state = container.read(provider).requireValue;
      expect((state.error as AppException?)?.code, code);
      expect(
        state.outbox
            .refusedForDoorGuest('function-1', 'guest-1')
            .map((entry) => entry.lastErrorCode),
        [?code],
      );
      // The next try takes its place.
      expect(await record('markNoShow'), isTrue);
      final after = container.read(provider).requireValue;
      expect(after.error, isNull);
      expect(after.outbox.entries, isEmpty);
    });
  }

  test('what one door refused holds nobody up at the next', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    Future<bool> checkIn(String functionId) => controller.doorAction(
      functionId: functionId,
      guestId: 'guest-1',
      action: 'checkIn',
    );
    // Asked for offline, and refused once the phone is back.
    expect(await checkIn('function-1'), isTrue);
    mutator.doorRefusal = ProgramDoorRejectionReason.functionCheckInDisabled;
    await controller.sync();
    final refused = container
        .read(provider)
        .requireValue
        .outbox
        .refusedForDoorGuest('function-1', 'guest-1');
    expect(refused.single.doorRefusalCode, 'door-check-in-closed');
    offline = false;
    update();
    await container.pump();
    expect(await checkIn('function-2'), isTrue);
    expect(mutator.calls.last, 'door:guest-1:checkIn');
    expect(
      container
          .read(provider)
          .requireValue
          .outbox
          .refusedForDoorGuest('function-2', 'guest-1'),
      isEmpty,
    );
  });

  test('a change that an interrupted send left behind and the server then '
      'refuses does not take the next one with it', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    Future<bool> change(String action) => controller.doorAction(
      functionId: 'function-1',
      guestId: 'guest-1',
      action: action,
    );
    expect(await change('checkIn'), isTrue);
    offline = false;
    mutator
      ..error = StateError('the answer was lost')
      ..failOnce = true;
    update();
    await container.pump();
    await waitUntil(() => container.read(provider).asData?.value.error != null);
    expect(container.read(provider).requireValue.outbox.pendingCount, 1);
    mutator.doorRefusal = ProgramDoorRejectionReason.functionCheckInDisabled;
    expect(await change('markNoShow'), isTrue);
    expect(container.read(provider).requireValue.outbox.entries, isEmpty);
  });

  test('a refused number of people is not passed over by the check-in after '
      'it', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    Future<bool> change(String action, [int? party]) => controller.doorAction(
      functionId: 'function-1',
      guestId: 'guest-1',
      action: action,
      partySize: party,
    );
    expect(await change('partySizeAdjust', 4), isTrue);
    offline = false;
    mutator
      ..error = StateError('the answer was lost')
      ..failOnce = true;
    update();
    await container.pump();
    await waitUntil(() => container.read(provider).asData?.value.error != null);
    mutator.doorRefusal = ProgramDoorRejectionReason.invalidTransition;
    expect(await change('checkIn'), isFalse);
    expect(container.read(provider).requireValue.outbox.needsReviewCount, 2);
  });

  test(
    'taking a settled change away keeps what went wrong elsewhere',
    () async {
      offline = false;
      update();
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      mutator.doorRefusal = ProgramDoorRejectionReason.functionCheckInDisabled;
      await controller.doorAction(
        functionId: 'function-1',
        guestId: 'guest-1',
        action: 'checkIn',
      );
      final refused = container
          .read(provider)
          .requireValue
          .outbox
          .entries
          .single;
      await controller.dismissReview(
        refused.clientOperationId,
        keepsError: true,
      );
      final state = container.read(provider).requireValue;
      expect(state.outbox.entries, isEmpty);
      expect(state.error, isA<ValidationException>());
    },
  );

  test('a walk-in that was refused holds up no other', () async {
    offline = false;
    update();
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    Future<bool> walkIn(String name) =>
        controller.walkIn(functionId: 'function-1', displayName: name);
    mutator
      ..error = const ValidationException('closed')
      ..failOnce = true;
    expect(await walkIn('Anita Kapoor'), isFalse);
    expect(await walkIn('Dev Kapoor'), isTrue);
    expect(container.read(provider).requireValue.outbox.needsReviewCount, 1);
  });

  test('a second tap while the first is being saved waits its turn', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final first = controller.doorAction(
      functionId: 'function-1',
      guestId: 'guest-1',
      action: 'checkIn',
    );
    final second = controller.doorAction(
      functionId: 'function-1',
      guestId: 'guest-2',
      action: 'checkIn',
    );
    expect(await Future.wait([first, second]), [true, true]);
    final outbox = container.read(provider).requireValue.outbox;
    expect(outbox.forDoorGuest('function-1', 'guest-1'), isNotNull);
    expect(outbox.forDoorGuest('function-1', 'guest-2'), isNotNull);
  });

  test('a failure stays while the next guest is saved, and goes with the next '
      'try', () async {
    offline = false;
    update();
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    Future<bool> checkIn(String guestId) => controller.doorAction(
      functionId: 'function-1',
      guestId: guestId,
      action: 'checkIn',
    );
    mutator
      ..error = const ValidationException('conflict')
      ..failOnce = true;
    expect(await Future.wait([checkIn('guest-1'), checkIn('guest-2')]), [
      false,
      true,
    ]);
    expect(container.read(provider).requireValue.error, isNotNull);
    expect(await checkIn('guest-3'), isTrue);
    expect(container.read(provider).requireValue.error, isNull);
  });

  test('a tap that waits is saved although its page is left', () async {
    final page = container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final saved = Future.wait([
      for (final guestId in ['guest-1', 'guest-2'])
        controller.doorAction(
          functionId: 'function-1',
          guestId: guestId,
          action: 'checkIn',
        ),
    ]);
    watched.close();
    page.close();
    await container.pump();
    expect(await saved, [true, true]);
  });

  test(
    'account switch hides saved work and blocks callbacks from the old screen',
    () async {
      await container.read(provider.future);
      final old = container.read(provider.notifier);
      await old.observe(arrivalRow(), 'claim');
      account = 'other-account';
      update();
      await container.pump();
      await container.read(
        programOperationsControllerProvider('program-1', account).future,
      );
      expect(
        container
            .read(programOperationsStateProvider('program-1'))
            .requireValue
            .outbox
            .entries,
        isEmpty,
      );
      expect(await old.observe(arrivalRow(), 'markReady'), isFalse);
      expect(mutator.calls, isEmpty);
    },
  );

  test(
    'a save followed by an unknown sync failure preserves the command',
    () async {
      offline = false;
      update();
      await container.read(provider.future);
      mutator.error = StateError('response lost');
      final controller = container.read(provider.notifier);
      expect(await controller.observe(arrivalRow(), 'claim'), isFalse);
      final saved = container.read(provider).requireValue;
      expect(saved.outbox.pendingCount, 1);
      expect(saved.error, isA<StateError>());
      final id = saved.outbox.entries.single.clientOperationId;
      mutator.error = null;
      expect(await controller.sync(), isTrue);
      expect(mutator.calls, everyElement(endsWith(id)));
      expect(container.read(provider).requireValue.outbox.entries, isEmpty);
    },
  );

  test('failed initial storage load is exposed and can be retried', () async {
    final memory = MemoryCommandJournalStorage();
    openStorage = () async => throw StateError('storage unavailable');
    await expectLater(
      container.read(provider.future),
      throwsA(isA<BackendOperationException>()),
    );
    expect(
      container.read(programOperationsStateProvider('program-1')).hasError,
      isTrue,
    );
    openStorage = () async => memory;
    container.invalidate(provider);
    expect((await container.read(provider.future)).outbox.entries, isEmpty);
  });

  test(
    'reconnect during append flushes after save and serializes double taps',
    () async {
      await container.read(provider.future);
      final memory = MemoryCommandJournalStorage();
      final saving = Completer<void>();
      final release = Completer<void>();
      openStorage = () async {
        if (!saving.isCompleted) saving.complete();
        await release.future;
        return memory;
      };
      final controller = container.read(provider.notifier);
      final pending = controller.observe(arrivalRow(), 'claim');
      await saving.future;
      expect(await controller.observe(arrivalRow(), 'claim'), isFalse);
      offline = false;
      update();
      await container.pump();
      release.complete();
      expect(await pending, isTrue);
      await waitUntil(
        () =>
            container.read(provider).asData?.value.outbox.entries.isEmpty ??
            false,
      );
      expect(container.read(provider).requireValue.outbox.entries, isEmpty);
      expect(mutator.calls.length, 1);
    },
  );
}

Future<void> waitUntil(bool Function() done) async {
  for (var attempt = 0; attempt < 100 && !done(); attempt++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(done(), isTrue, reason: 'The queued operation did not settle.');
}
