import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_l10n/l10n.dart';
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
  /// On the button, whose place a tablet opens the share panel from.
  final _exportKey = GlobalKey();
  bool _exporting = false;
  Object? _error;

  bool get _current {
    if (!mounted) return false;
    final uid = catchAsyncStateFromAsyncValue(ref.read(uidProvider));
    return uid.isSettledData && uid.value == widget.accountId;
  }

  Future<void> _export() async {
    if (_exporting || !_current) return;
    final box = _exportKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final subject = context.l10n.programsRecoverySubject;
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
    final l10n = context.l10n;
    final error = current
        ? _error
        : const SignInRequiredException('export saved operations');
    return CatchSheet.sections(
      [
        CatchSection(children: [CatchText(l10n.programsRecoveryNote)]),
      ],
      title: l10n.programsRecoveryTitle,
      subtitle: l10n.programsRecoveryBody,
      error: error == null ? null : appErrorMessage(error, l10n: l10n),
      primary: CatchDockAction(
        key: _exportKey,
        label: l10n.programsRecoveryExport,
        loading: _exporting,
        onPressed: current ? _export : null,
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
    this.guestNames = const {},
  });
  final String programId;
  final String accountId;
  final String? pickupPointId;

  /// The names of the door's guests, by their ID.
  final Map<String, String> guestNames;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final accountMatches =
        uidState.isSettledData && uidState.value == accountId;
    final operations = catchAsyncStateFromAsyncValue(
      ref.watch(programOperationsStateProvider(programId)),
    ).value;
    final rosterState = catchAsyncStateFromAsyncValue(
      ref.watch(programArrivalsRosterViewProvider(programId, pickupPointId)),
    );
    final roster = rosterState.isSettledData ? rosterState.value?.value : null;
    final names = {
      for (final row in roster?.rows ?? const <ArrivalsRosterRow>[])
        row.legId: row.guestDisplayName,
    };
    final entries = accountMatches
        ? operations?.outbox.entries
                  .where(
                    (entry) =>
                        entry.status ==
                        ProgramOperationOutboxStatus.needsReview,
                  )
                  .toList() ??
              <ProgramOperationOutboxEntry>[]
        : <ProgramOperationOutboxEntry>[];
    final l10n = context.l10n;
    String nameOf(Object? legId) =>
        names[legId] ?? l10n.programsOperationsGuestUnavailable;
    return CatchSheet.sections(
      [
        CatchSection(
          empty: l10n.programsOperationsReviewEmpty,
          footer: entries.isEmpty
              ? null
              : CatchText(
                  l10n.programsOperationsReviewNote,
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                ),
          children: [
            for (final entry in entries)
              CatchTaskRow.action(
                key: ValueKey<String>(
                  'program-operation-${entry.clientOperationId}',
                ),
                title: _operationLabel(context, entry),
                support: [
                  switch (entry.kind) {
                    ProgramOperationKind.dispatch =>
                      (entry.payload['legIds']! as List).map(nameOf).join(', '),
                    ProgramOperationKind.legObservation => nameOf(
                      entry.payload['legId'],
                    ),
                    ProgramOperationKind.doorAction =>
                      guestNames[entry.payload['guestId']] ??
                          l10n.programsOperationsGuestUnavailable,
                    ProgramOperationKind.walkIn =>
                      entry.payload['displayName']! as String,
                  },
                  AppTimeFormatters.dateTime(entry.createdAt),
                  // A closed door opens nobody's sheet, so it says why here.
                  if (entry.kind == ProgramOperationKind.doorAction)
                    appErrorMessage(
                      ValidationException(
                        'The door change was refused.',
                        code: entry.doorRefusalCode,
                      ),
                      l10n: l10n,
                    ),
                ].join(' · '),
                action: CatchRowEndAction(
                  label: l10n.programsOperationsDismiss,
                  onPressed: () => ref
                      .read(
                        programOperationsControllerProvider(
                          programId,
                          accountId,
                        ).notifier,
                      )
                      .dismissReview(entry.clientOperationId),
                ),
              ),
          ],
        ),
      ],
      title: l10n.programsOperationsReviewTitle,
      subtitle: entries.isEmpty ? null : l10n.programsOperationsReviewBody,
      error: switch (operations?.error) {
        final error? => appErrorMessage(error, l10n: l10n),
        null => null,
      },
      secondary: CatchDockAction(
        label: l10n.sharedActionDone,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}

String _operationLabel(
  BuildContext context,
  ProgramOperationOutboxEntry entry,
) {
  final l10n = context.l10n;
  return switch (entry.kind) {
    ProgramOperationKind.dispatch => l10n.programsOperationsDeparture(
      plate: entry.payload['plateDisplay']! as String,
    ),
    ProgramOperationKind.walkIn => l10n.hostStaffDoorAddWalkIn,
    _ => switch (entry.payload['action']) {
      'claim' => l10n.programsOperationsClaim,
      'unclaim' => l10n.programsOperationsUnclaim,
      'markReady' => l10n.programsOperationsReady,
      'checkIn' => l10n.hostStaffDoorCheckIn,
      'undoCheckIn' => l10n.hostStaffDoorUndoCheckIn,
      'markNoShow' => l10n.hostStaffDoorMarkNoShow,
      'partySizeAdjust' => l10n.hostStaffDoorCame,
      _ => l10n.programsOperationsDisrupted,
    },
  };
}
