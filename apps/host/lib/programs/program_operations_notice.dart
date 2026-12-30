import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/staff/staff_read_retention.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/data/program_operations_outbox.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Exports preserved local program operations through an account-fenced share flow.
class ProgramJournalRecoverySheet extends ConsumerStatefulWidget {
  const ProgramJournalRecoverySheet({super.key, required this.accountId});
  final String accountId;

  @override
  ConsumerState<ProgramJournalRecoverySheet> createState() =>
      _ProgramJournalRecoverySheetState();
}

class _ProgramJournalRecoverySheetState
    extends ConsumerState<ProgramJournalRecoverySheet> {
  bool _exporting = false;
  Object? _error;

  bool get _current {
    if (!mounted) return false;
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider));
    return uid.isSettledData && uid.value == widget.accountId;
  }

  Future<void> _export(BuildContext buttonContext) async {
    if (_exporting || !_current) return;
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final subject = context.l10n.programsRecoveryTitle;
    setState(() {
      _exporting = true;
      _error = null;
    });
    try {
      final json = await ref
          .read(programOperationsOutboxProvider)
          .exportRecovery(widget.accountId);
      if (!_current) return;
      // provider-graph: ownership-widget-async:_ProgramJournalRecoverySheetState._export:await:externalShareControllerProvider.shareJsonFile watch CAT156 -- Existing bounded review signal at _ProgramJournalRecoverySheetState._export (await:externalShareControllerProvider.shareJsonFile). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await ref
          .read(externalShareControllerProvider)
          .shareJsonFile(
            json: json,
            fileName: 'catch-program-operations-recovery.json',
            subject: subject,
            origin: origin,
          );
    } on Object catch (error) {
      if (_current) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final current = uid.isSettledData && uid.value == widget.accountId;
    return CatchSheet.standard(
      footer: Builder(
        builder: (buttonContext) => CatchButton.sheet(
          role: CatchButtonEmphasis.commit,

          label: context.l10n.programsRecoveryExport,
          status: _exporting
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          onPressed: current && !_exporting
              ? () => _export(buttonContext)
              : null,
        ),
      ),
      title: context.l10n.programsRecoveryTitle,
      subtitle: context.l10n.programsRecoveryBody,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!current)
            CatchBanner.error(
              message: appErrorMessage(
                const SignInRequiredException('export saved operations'),
                l10n: context.l10n,
              ),
            ),
          if (current && _error != null)
            CatchBanner.error(
              message: appErrorMessage(_error!, l10n: context.l10n),
            ),
        ],
      ),
    );
  }
}

class ProgramOperationReviewSheet extends ConsumerWidget {
  const ProgramOperationReviewSheet({
    super.key,
    required this.programId,
    required this.accountId,
    required this.pickupPointId,
  });
  final String programId;
  final String accountId;
  final String? pickupPointId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final accountMatches =
        uidState.isSettledData && uidState.value == accountId;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(programOperationsStateProvider(programId)),
    );
    final operations = accountMatches ? read.value : null;
    final rosterState = staffReadState(
      ref.watch(programArrivalsRosterViewProvider(programId, pickupPointId)),
    );
    final names = {
      for (final row
          in rosterState.value?.value.rows ?? const <ArrivalsRosterRow>[])
        row.legId: row.guestDisplayName,
    };
    final entries = [
      for (final entry
          in operations?.outbox.entries ??
              const <ProgramOperationOutboxEntry>[])
        if (entry.status == ProgramOperationOutboxStatus.needsReview) entry,
    ];
    // Why the saved changes are not known: the phone could not read them, or
    // they belong to an account that is no longer signed in.
    final failure = switch (uidState) {
      CatchAsyncState(isSettledData: true) when !accountMatches =>
        const SignInRequiredException('manage program work'),
      CatchAsyncState(:final error?) => error,
      _ when operations == null => read.error,
      _ when isProgramJournalFailure(operations.error) => operations.error,
      _ => null,
    };
    return CatchSheet.standard(
      title: context.l10n.programsOperationsReviewTitle,
      subtitle: context.l10n.programsOperationsReviewBody,
      child: CatchStack(
        children: [
          // What is not known is never "no changes": these are changes someone
          // made and may have to put right.
          if (entries.isEmpty)
            if (failure != null)
              CatchSection.failed(
                key: const ValueKey<String>('program-review-failed'),
                message: context.l10n.loadFailedSavedChanges,
                retryLabel: context.l10n.sharedActionTryAgain,
                onRetry: () => uidState.error != null
                    ? ref.invalidate(uidProvider)
                    : ref.invalidate(
                        programOperationsControllerProvider(
                          programId,
                          accountId,
                        ),
                      ),
              )
            else if (operations == null)
              const CatchSection.loading()
            else
              CatchSection(
                whenEmpty: CatchEmptyReason.allClear(
                  title: context.l10n.emptyOfflineChangesTitle,
                ),
                children: const [],
              ),
          for (final entry in entries)
            CatchSurface(
              padding: CatchSurfacePadding.md,
              child: CatchStack(
                gap: CatchStackGap.g4,
                children: [
                  CatchText(
                    _operationLabel(context, entry),
                    variant: CatchTextVariant.titleRow,
                  ),
                  CatchText(
                    AppTimeFormatters.dateTime(entry.createdAt),
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
                  switch (entry.kind) {
                    ProgramOperationKind.walkIn => CatchText(
                      entry.payload['displayName']! as String,
                    ),
                    // The names come from the arrivals: until they answer,
                    // nobody has said they are unavailable.
                    ProgramOperationKind.dispatch ||
                    ProgramOperationKind.legObservation =>
                      rosterState.hasData || rosterState.error != null
                          ? CatchText(
                              [
                                for (final id
                                    in entry.kind ==
                                            ProgramOperationKind.dispatch
                                        ? entry.payload['legIds']! as List
                                        : [entry.payload['legId']])
                                  names[id] ??
                                      context
                                          .l10n
                                          .programsOperationsGuestUnavailable,
                              ].join(', '),
                            )
                          : const CatchSkeleton.content(
                              child: CatchText(CatchSkeleton.samplePersonName),
                            ),
                    ProgramOperationKind.doorAction => CatchText(
                      context.l10n.programsOperationsGuestUnavailable,
                    ),
                  },
                  CatchButton(
                    label: context.l10n.programsOperationsDismiss,
                    variant: CatchButtonVariant.secondary,
                    onPressed: operations?.busy != false
                        ? null
                        : () => ref
                              .read(
                                programOperationsControllerProvider(
                                  programId,
                                  accountId,
                                ).notifier,
                              )
                              .dismissReview(entry.clientOperationId),
                  ),
                ],
              ),
            ),
          if (operations?.error case final error?)
            CatchBanner.error(
              message: appErrorMessage(error, l10n: context.l10n),
            ),
        ],
      ),
    );
  }
}

String _operationLabel(
  BuildContext context,
  ProgramOperationOutboxEntry entry,
) => switch (entry.kind) {
  ProgramOperationKind.dispatch => context.l10n.programsOperationsDeparture(
    plate: entry.payload['plateDisplay']! as String,
  ),
  ProgramOperationKind.walkIn => context.l10n.hostStaffDoorWalkIn,
  ProgramOperationKind.doorAction => switch (entry.payload['action']) {
    'checkIn' => context.l10n.hostStaffDoorCheckIn,
    'undoCheckIn' => context.l10n.hostStaffDoorUndoCheckIn,
    'markNoShow' => context.l10n.hostStaffDoorMarkNoShow,
    _ => context.l10n.programsOperationsPartySize,
  },
  ProgramOperationKind.legObservation => switch (entry.payload['action']) {
    'claim' => context.l10n.programsOperationsClaim,
    'unclaim' => context.l10n.programsOperationsUnclaim,
    'markReady' => context.l10n.programsOperationsReady,
    _ => context.l10n.programsOperationsDisrupted,
  },
};

/// Whether this phone could not read its own saved work, as opposed to not
/// being able to send it.
bool isProgramJournalFailure(Object? error) =>
    error is AppException &&
    const {
      'local-journal-unavailable',
      'local-journal-quarantined',
    }.contains(error.code);
