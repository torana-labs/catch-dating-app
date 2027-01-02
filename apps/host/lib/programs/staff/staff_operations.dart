import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/program_operations_notice.dart';
import 'package:catch_host_app/programs/staff/staff_saving_rows.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_operations_notice_list.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The operations outbox as a staff screen reads it: what this phone holds,
/// whether a send is on its way, and the last failure.
@immutable
class StaffOperations {
  const StaffOperations({
    required this.outbox,
    required this.busy,
    this.error,
    this.accountId,
  });

  final ProgramOperationOutboxSummary outbox;

  /// A command or send is on its way, or the outbox has not loaded.
  final bool busy;
  final Object? error;

  /// The signed-in account the outbox belongs to.
  final String? accountId;
}

/// The arrivals roster, dispatch and the door write through the program's
/// operations outbox: a change made in a dead zone is kept on the phone and
/// replayed with the same operation id. This wires a staff screen to it.
mixin StaffOperationsScreen<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  /// The program whose outbox this screen writes to.
  String get operationsProgramId;

  /// The pickup point whose roster names the refused changes, if any.
  String? get operationsPickupPointId => null;

  /// The names of the guests this screen shows, for its refused changes.
  Map<String, String> get operationsGuestNames => const {};

  /// Watches the outbox and the signed-in account.
  StaffOperations watchOperations() {
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final accountId = uid.isSettledData ? uid.value : null;
    final operations = catchAsyncStateFromAsyncValue(
      ref.watch(programOperationsStateProvider(operationsProgramId)),
    );
    final current = operations.value;
    return StaffOperations(
      outbox: current?.outbox ?? const ProgramOperationOutboxSummary([]),
      busy: !operations.isSettledData || current == null || current.busy,
      error: operations.error ?? current?.error,
      accountId: accountId,
    );
  }

  /// The controller that queues commands for [accountId].
  ProgramOperationsController? operationsController(String? accountId) =>
      accountId == null
      ? null
      : ref.read(
          programOperationsControllerProvider(
            operationsProgramId,
            accountId,
          ).notifier,
        );

  /// The rows whose last tap is still being saved.
  final saving = StaffSavingRows();

  /// Runs what was tapped for row [id], which looks like [before]. Until it is
  /// through the row says so, and takes no second tap; other rows do.
  Future<bool> act(
    String id,
    String? accountId,
    Future<bool> Function(ProgramOperationsController controller) command, {
    Object? before,
  }) async {
    final controller = operationsController(accountId);
    if (controller == null || !saving.start(id, before)) return false;
    setState(() {});
    var saved = false;
    try {
      return saved = await command(controller);
    } finally {
      saving.finish(id, saved: saved);
      if (mounted) setState(() {});
    }
  }

  /// What went wrong, in the words the person reads.
  String? operationsErrorMessage(StaffOperations operations) =>
      switch (operations.error) {
        final error? => appErrorMessage(error, l10n: context.l10n),
        null => null,
      };

  /// What the page says when it is not plainly live, for its dock: a notice that
  /// comes or goes there moves nothing on the page. Null when there is nothing.
  /// An open sheet whose own try failed says so itself ([errorInSheet]).
  StaffNotices? operationsNotices(
    StaffOperations operations, {
    DateTime? savedAt,
    bool errorInSheet = false,
  }) {
    final errorMessage = errorInSheet
        ? null
        : operationsErrorMessage(operations);
    return savedAt == null &&
            operations.outbox.entries.isEmpty &&
            errorMessage == null
        ? null
        : StaffNotices(
            savedAt: savedAt,
            outbox: operations.outbox,
            busy: operations.busy,
            errorMessage: errorMessage,
            onSync: () => syncOperations(operations),
            onReview: () => reviewOperations(operations),
            onSaveCopy: saveCopyOf(operations),
          );
  }

  /// Sends what the phone holds now, or reloads the outbox if it never
  /// loaded.
  void syncOperations(StaffOperations operations) {
    final accountId = operations.accountId;
    if (accountId == null) return;
    final provider = programOperationsControllerProvider(
      operationsProgramId,
      accountId,
    );
    if (ref.read(provider).asData == null) {
      ref.invalidate(provider);
    } else {
      unawaited(ref.read(provider.notifier).sync());
    }
  }

  /// Opens the refused changes so the person can drop them.
  void reviewOperations(StaffOperations operations) {
    final accountId = operations.accountId;
    if (accountId == null) return;
    unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => ProgramOperationReviewSheet(
          programId: operationsProgramId,
          accountId: accountId,
          pickupPointId: operationsPickupPointId,
          guestNames: operationsGuestNames,
        ),
      ),
    );
  }

  /// Save a copy, offered only when the phone could not read its journal.
  VoidCallback? saveCopyOf(StaffOperations operations) {
    final accountId = operations.accountId;
    final error = operations.error;
    if (accountId == null ||
        error is! AppException ||
        !const {
          'local-journal-unavailable',
          'local-journal-quarantined',
        }.contains(error.code)) {
      return null;
    }
    return () => unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => ProgramJournalRecoverySheet(accountId: accountId),
      ),
    );
  }
}
