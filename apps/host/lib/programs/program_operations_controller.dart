import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_operations_outbox.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/dispatch_manifest.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operation_projection.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_operations_controller.g.dart';

class ProgramOperationsState {
  const ProgramOperationsState({
    this.outbox = const ProgramOperationOutboxSummary([]),
    this.busy = false,
    this.error,
  });
  final ProgramOperationOutboxSummary outbox;
  final bool busy;
  final Object? error;
}

/// The wrapper switches family instances immediately when the account changes.
@riverpod
AsyncValue<ProgramOperationsState> programOperationsState(
  Ref ref,
  String programId,
) {
  final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
  final uid = uidState.isSettledData ? uidState.value : null;
  if (uid == null || uid.isEmpty) {
    return AsyncError(
      const SignInRequiredException('manage program work'),
      StackTrace.current,
    );
  }
  return ref.watch(programOperationsControllerProvider(programId, uid));
}

@riverpod
class ProgramOperationsController extends _$ProgramOperationsController {
  /// The last command asked for, which the next one waits for.
  Future<void> _last = Future.value();

  /// The commands that have not come through yet.
  final _waiting = <String>{};

  @override
  Future<ProgramOperationsState> build(
    String programId,
    String accountId,
  ) async {
    ref.listen(isObviouslyOfflineProvider, (previous, offline) {
      if (previous == true && !offline && state.asData != null) {
        unawaited(sync());
      }
    });
    ref.listen(uidProvider, (_, next) {
      if (next.asData?.value != accountId) {
        state = const AsyncData(
          ProgramOperationsState(
            error: SignInRequiredException('manage program work'),
          ),
        );
      }
    });
    final outbox = await ref
        .read(programOperationsOutboxProvider)
        .loadForProgram(accountId: accountId, programId: programId);
    _requireAccount();
    if (ref.read(isObviouslyOfflineProvider)) {
      return ProgramOperationsState(outbox: outbox);
    }
    try {
      final synced = await ref
          .read(programOperationsOutboxProvider)
          .flushProgram(accountId: accountId, programId: programId);
      _requireAccount();
      if (outbox.pendingCount != synced.pendingCount) _refreshReads();
      return ProgramOperationsState(outbox: synced);
    } on Object catch (error) {
      _requireAccount();
      final preserved = await _loadOutboxOr(outbox);
      _requireAccount();
      if (outbox.pendingCount != preserved.pendingCount) _refreshReads();
      return ProgramOperationsState(outbox: preserved, error: error);
    }
  }

  bool get _current =>
      ref.mounted && ref.read(uidProvider).asData?.value == accountId;

  void _requireAccount() {
    if (!_current) {
      throw const SignInRequiredException('manage program work');
    }
  }

  void _refreshReads() {
    // Arrivals and trips are listeners and deliver the change themselves.
    ref.invalidate(programTransportPlanProvider);
  }

  /// Runs [action] once every command asked for before it is through: at a
  /// busy door the next guest is checked in while the last one is still being
  /// saved, and neither tap may be lost. A second tap for the same [command]
  /// is not another one.
  Future<bool> _run(
    Future<ProgramOperationOutboxSummary> Function(
      ProgramOperationOutboxSummary current,
    )
    action, {
    String? command,
    bool keepsError = false,
  }) async {
    if (!_current) return false;
    if (command != null && !_waiting.add(command)) return false;
    // What is asked for is saved, also when its page is left meanwhile.
    final alive = ref.keepAlive();
    // An error that showed as this was asked for has been seen. One that comes
    // while this waits has not, so this does not take it away.
    final seen = keepsError ? null : state.asData?.value.error;
    final turn = _last.then((_) => _runNow(action, seen: seen));
    _last = turn;
    try {
      return await turn;
    } finally {
      _waiting.remove(command);
      alive.close();
    }
  }

  Future<bool> _runNow(
    Future<ProgramOperationOutboxSummary> Function(
      ProgramOperationOutboxSummary current,
    )
    action, {
    required Object? seen,
  }) async {
    if (!_current) return false;
    if (state.asData == null && state.isLoading) {
      // Tapped before the phone has read its saved work.
      try {
        await future;
      } on Object {
        return false; // The state says why.
      }
    }
    final current = state.asData?.value;
    if (!_current || current == null) return false;
    final unseen = identical(current.error, seen) ? null : current.error;
    state = AsyncData(
      ProgramOperationsState(outbox: current.outbox, busy: true, error: unseen),
    );
    try {
      final result = await action(current.outbox);
      _requireAccount();
      state = AsyncData(ProgramOperationsState(outbox: result, error: unseen));
      _refreshReads();
      return true;
    } on Object catch (error) {
      if (!_current) return false;
      final preserved = await _loadOutboxOr(current.outbox);
      if (_current) {
        state = AsyncData(
          ProgramOperationsState(outbox: preserved, error: error),
        );
        _refreshReads();
      }
      return false;
    }
  }

  Future<ProgramOperationOutboxSummary> _loadOutboxOr(
    ProgramOperationOutboxSummary fallback,
  ) async {
    try {
      return await ref
          .read(programOperationsOutboxProvider)
          .loadForProgram(accountId: accountId, programId: programId);
    } on Object {
      // Keep the last visible queue if storage is temporarily unavailable.
      return fallback;
    }
  }

  Future<ProgramOperationOutboxSummary> _enqueue(
    ProgramOperationOutboxEntry entry,
  ) async {
    final result = await ref
        .read(programOperationsOutboxProvider)
        .enqueueAndAttempt(
          accountId: accountId,
          offline: ref.read(isObviouslyOfflineProvider),
          entry: entry,
        );
    for (final saved in result.entries) {
      if (saved.clientOperationId != entry.clientOperationId ||
          saved.status != ProgramOperationOutboxStatus.needsReview) {
        continue;
      }
      throw ValidationException(
        'This saved operation needs review before it can be recorded.',
        // At the door the page says why itself, over the guest.
        code: entry.kind == ProgramOperationKind.doorAction
            ? saved.doorRefusalCode
            : 'program-operation-needs-review',
      );
    }
    return result;
  }

  Future<bool> sync() => _run(
    (_) => ref
        .read(programOperationsOutboxProvider)
        .flushProgram(accountId: accountId, programId: programId),
  );

  /// Takes a refused change away. What went wrong elsewhere on the page stays
  /// said with [keepsError].
  Future<bool> dismissReview(String commandId, {bool keepsError = false}) =>
      _run(
        (_) => ref
            .read(programOperationsOutboxProvider)
            .clearNeedsReview(
              accountId: accountId,
              programId: programId,
              commandId: commandId,
            ),
        keepsError: keepsError,
      );

  Future<bool> observe(
    ArrivalsRosterRow row,
    String action, {
    String? manualCurbNote,
  }) => _run((outbox) {
    final projected = projectProgramArrival(row, outbox);
    if (projected.blocked) {
      throw const ValidationException(
        'Review this journey before recording more work.',
        code: 'program-operation-needs-review',
      );
    }
    final now = DateTime.now();
    return _enqueue(
      ProgramOperationOutboxEntry.legObservation(
        programId: programId,
        legId: row.legId,
        action: action,
        clientOperationId: 'arrival_${now.microsecondsSinceEpoch}_$action',
        createdAt: now,
        expectedRevision: row.revision,
        afterObservation: projected.afterObservation,
        manualCurbNote: manualCurbNote,
      ),
    );
  }, command: '$action ${row.legId}');

  Future<bool> dispatch({
    required ProgramArrivalsRoster roster,
    required String pickupPointId,
    required String vehicleClassId,
    required String plateDisplay,
    required List<String> legIds,
    String? destinationHotelId,
    String? destinationLabel,
    String? vendorId,
  }) => _run((outbox) {
    if (roster.programId != programId) {
      throw const ValidationException(
        'The manifest belongs to another program.',
        code: 'program-manifest-reload-required',
      );
    }
    final fences = captureDispatchLegRevisions(roster, legIds, outbox: outbox);
    final now = DateTime.now();
    return _enqueue(
      ProgramOperationOutboxEntry.dispatch(
        programId: programId,
        pickupPointId: pickupPointId,
        vehicleClassId: vehicleClassId,
        plateDisplay: plateDisplay,
        legIds: legIds,
        destinationHotelId: destinationHotelId,
        destinationLabel: destinationLabel,
        vendorId: vendorId,
        expectedLegRevisions: fences,
        clientOperationId: 'dispatch_${now.microsecondsSinceEpoch}',
        createdAt: now,
      ),
    );
  }, command: 'dispatch ${legIds.join(' ')}');

  /// Queues one door journal action. The server folds it through the durable
  /// journal, so a retry of this entry reports `duplicate` harmlessly.
  Future<bool> doorAction({
    required String functionId,
    required String guestId,
    required String action,
    int? partySize,
    String? note,
  }) => _run((outbox) async {
    // Their sheet said why the last change was refused, so this one takes its
    // place instead of waiting behind it.
    for (final refused in outbox.refusedForDoorGuest(functionId, guestId)) {
      await ref
          .read(programOperationsOutboxProvider)
          .clearNeedsReview(
            accountId: accountId,
            programId: programId,
            commandId: refused.clientOperationId,
          );
    }
    ProgramOperationOutboxEntry change() {
      final now = DateTime.now();
      return ProgramOperationOutboxEntry.doorAction(
        programId: programId,
        functionId: functionId,
        guestId: guestId,
        action: action,
        partySize: partySize,
        note: note,
        clientOperationId:
            'door_${now.microsecondsSinceEpoch}_${action}_$guestId',
        createdAt: now,
      );
    }

    try {
      return await _enqueue(change());
    } on ValidationException {
      // An earlier change, left waiting by an interrupted send, was refused
      // just now and took this one with it. This one takes its place, unless
      // that was the number who came: nobody has been told it isn't saved.
      final held = await _loadOutboxOr(outbox);
      final refused = held.refusedForDoorGuest(functionId, guestId);
      if (refused.length < 2 ||
          refused.last.payload['action'] != action ||
          refused.any(
            (entry) => entry.payload['action'] == 'partySizeAdjust',
          )) {
        rethrow;
      }
      for (final entry in refused) {
        await ref
            .read(programOperationsOutboxProvider)
            .clearNeedsReview(
              accountId: accountId,
              programId: programId,
              commandId: entry.clientOperationId,
            );
      }
      return _enqueue(change());
    }
  }, command: '$action $functionId $guestId');

  /// Queues a walk-in registration; the guest id derives from the operation
  /// id server-side, so replays return the original guest.
  Future<bool> walkIn({
    required String functionId,
    required String displayName,
    int? partySize,
    String? note,
  }) => _run((outbox) {
    final now = DateTime.now();
    return _enqueue(
      ProgramOperationOutboxEntry.walkIn(
        programId: programId,
        functionId: functionId,
        displayName: displayName,
        partySize: partySize,
        note: note,
        clientOperationId: 'walkin_${now.microsecondsSinceEpoch}',
        createdAt: now,
      ),
    );
  }, command: 'walkIn $functionId $displayName');
}
