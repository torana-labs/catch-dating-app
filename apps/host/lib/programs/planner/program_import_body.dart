import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_difference_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The fields the board maps, in board order; the rest stay on Skip it
/// unless the file suggests them.
const hostProgramImportFields = [
  ProgramManifestField.displayName,
  ProgramManifestField.phoneE164,
  ProgramManifestField.householdLabel,
  ProgramManifestField.groupLabels,
  ProgramManifestField.flightNumber,
  ProgramManifestField.scheduledArrivalAt,
  ProgramManifestField.destinationHotelName,
];

/// Detaching a party-blocked journey from the guest list check: which
/// journey awaits confirmation, whether the command is running, and the
/// three moves. Null on the body when the viewer cannot detach.
@immutable
class HostProgramImportDetach {
  const HostProgramImportDetach({
    required this.onAsk,
    required this.onConfirm,
    required this.onCancel,
    this.confirmingLegId,
    this.pending = false,
  });

  /// The journey whose confirmation shows under its row.
  final String? confirmingLegId;
  final bool pending;
  final ValueChanged<ProgramManifestPartyJourney> onAsk;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
}

/// Adding the guest list in board order: the file with Change, how many
/// guests and households the check found, what each column is, and the
/// rows that need a look.
class HostProgramImportBody extends StatelessWidget {
  const HostProgramImportBody({
    super.key,
    required this.table,
    required this.mapping,
    required this.preview,
    required this.issues,
    required this.onPick,
    required this.onMap,
    this.committed,
    this.error,
    this.detach,
    this.differences,
    this.onSettle,
  });

  /// Null until a file is picked.
  final HostRosterTable? table;
  final Map<ProgramManifestField, int?> mapping;

  /// The server check of the mapped rows; null until it ran.
  final ProgramManifestImportResult? preview;
  final ProgramManifestImportResult? committed;

  /// Rows the mapping could not read, as (row number, reason).
  final List<({int index, String reason})> issues;
  final VoidCallback onPick;
  final void Function(ProgramManifestField field, int? column) onMap;

  /// The last failure, already in words.
  final String? error;

  /// Null when the viewer lacks the coordinator duty.
  final HostProgramImportDetach? detach;

  /// Guests an earlier list described differently; null while they load or
  /// when the viewer cannot settle them.
  final ProgramGuestDifferences? differences;
  final ValueChanged<ProgramGuestDifference>? onSettle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final table = this.table;
    final preview = this.preview;
    final committed = this.committed;
    final detach = this.detach;
    final serverIssues = preview?.rowErrors ?? const [];
    final differences = this.differences;
    final settle = onSettle;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (error != null)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: error!,
          ),
        if (committed != null)
          CatchNotice.inline(
            tone: CatchNoticeTone.success,
            icon: CatchIcons.check,
            title: l10n.hostProgramImportDone,
            body: l10n.hostProgramImportDoneBody(
              created: committed.guestsCreated,
              updated: committed.guestsUpdated,
            ),
          ),
        CatchSection(
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('host-programme-import-file'),
              icon: CatchIcons.document,
              title: table?.fileName ?? l10n.hostProgramImportNoFile,
              subtitle: table == null
                  ? l10n.hostProgramImportFileHelp
                  : l10n.hostProgramImportRows(count: table.rows.length),
              end: CatchRowEnd.action(
                label: table == null
                    ? l10n.hostProgramImportPick
                    : l10n.hostProgramImportChange,
                onPressed: committed == null ? onPick : null,
              ),
              onTap: null,
            ),
          ],
        ),
        // Before a file is picked and once it is added: while columns are
        // being matched, the rows of this file come first.
        if (differences != null &&
            settle != null &&
            differences.guests.isNotEmpty &&
            (table == null || committed != null))
          CatchSection(
            title: l10n.hostProgramImportDifferences(
              count: differences.guests.length,
            ),
            note: differences.truncated
                ? l10n.hostProgramImportDifferencesMore
                : l10n.hostProgramImportDifferencesNote,
            children: [
              for (final guest in differences.guests)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-programme-import-difference-${guest.guestId}',
                  ),
                  marker: CatchIndexRowTone.warning,
                  title: guest.displayName,
                  subtitle: [
                    for (final field in guest.fields.keys)
                      programGuestFieldLabel(l10n, field),
                  ].join(' · '),
                  onTap: () => settle(guest),
                  end: const CatchRowEnd.opens(),
                ),
            ],
          ),
        if (preview != null)
          CatchText(
            l10n.hostProgramImportFound(
              guests: preview.guestsCreated + preview.guestsUpdated,
              households: preview.householdsCreated,
            ),
            variant: CatchTextVariant.pageTitle,
          ),
        if (table != null) ...[
          CatchSection(
            title: l10n.hostProgramImportColumns,
            dividers: CatchSectionPlacement.none,
            children: [
              for (final field in hostProgramImportFields)
                CatchField.select(
                  key: ValueKey<String>('host-programme-import-${field.name}'),
                  copy: copy,
                  title: programImportFieldLabel(l10n, field),
                  contractExemption:
                      'Which file column fills a manifest field.',
                  values: [
                    -1,
                    for (var i = 0; i < table.headers.length; i++) i,
                  ],
                  value: mapping[field] ?? -1,
                  itemLabelBuilder: (column) => column < 0
                      ? l10n.hostProgramImportSkip
                      : table.headers[column],
                  onChanged: committed != null
                      ? null
                      : (int? column) => onMap(
                          field,
                          column == null || column < 0 ? null : column,
                        ),
                ),
            ],
          ),
          if (issues.isNotEmpty || serverIssues.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramImportIssues(
                count: issues.length + serverIssues.length,
              ),
              note: l10n.hostProgramImportIssuesNote,
              children: [
                for (final issue in issues.take(20))
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-programme-import-issue-${issue.index}',
                    ),
                    marker: CatchIndexRowTone.warning,
                    title: l10n.hostProgramImportRow(row: issue.index + 1),
                    subtitle: issue.reason,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
                // A row its journey's travel party blocks offers Detach
                // from party under its reason, confirmed in place.
                for (final (:index, :message, :partyJourney)
                    in serverIssues.take(20)) ...[
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-programme-import-server-$index',
                    ),
                    marker: CatchIndexRowTone.warning,
                    title: l10n.hostProgramImportRow(row: index + 1),
                    subtitle: message,
                    footer:
                        detach == null ||
                            partyJourney == null ||
                            detach.confirmingLegId == partyJourney.legId
                        ? null
                        : CatchButton(
                            key: ValueKey<String>(
                              'host-programme-import-detach-$index',
                            ),
                            label: l10n.hostProgramImportDetach,
                            variant: CatchButtonVariant.secondary,
                            size: CatchButtonSize.sm,
                            onPressed: detach.pending || committed != null
                                ? null
                                : () => detach.onAsk(partyJourney),
                          ),
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
                  if (detach != null &&
                      partyJourney != null &&
                      detach.confirmingLegId == partyJourney.legId)
                    CatchNotice.inline(
                      key: ValueKey<String>(
                        'host-programme-import-detach-confirm-$index',
                      ),
                      tone: CatchNoticeTone.warning,
                      title: l10n.hostProgramImportDetachTitle,
                      body: l10n.hostProgramImportDetachBody,
                      footer: CatchStack(
                        direction: CatchStackDirection.row,
                        gap: CatchStackGap.g8,
                        children: [
                          CatchButton(
                            key: const ValueKey<String>(
                              'host-programme-import-detach-yes',
                            ),
                            label: l10n.hostProgramImportDetachConfirm,
                            size: CatchButtonSize.sm,
                            status: detach.pending
                                ? CatchButtonStatus.loading
                                : CatchButtonStatus.idle,
                            onPressed: detach.pending ? null : detach.onConfirm,
                          ),
                          CatchButton(
                            key: const ValueKey<String>(
                              'host-programme-import-detach-no',
                            ),
                            label: l10n.hostProgramImportDetachKeep,
                            variant: CatchButtonVariant.quiet,
                            size: CatchButtonSize.sm,
                            onPressed: detach.pending ? null : detach.onCancel,
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
        ],
      ],
    );
  }
}

String programImportFieldLabel(
  AppLocalizations l10n,
  ProgramManifestField field,
) => switch (field) {
  ProgramManifestField.displayName => l10n.hostProgramImportName,
  ProgramManifestField.phoneE164 => l10n.hostProgramSetupPhone,
  ProgramManifestField.householdLabel => l10n.hostProgramGuestsColumnHousehold,
  ProgramManifestField.groupLabels => l10n.hostProgramImportGroups,
  ProgramManifestField.flightNumber => l10n.hostProgramImportFlight,
  ProgramManifestField.scheduledArrivalAt => l10n.hostProgramImportLands,
  ProgramManifestField.destinationHotelName => l10n.hostProgramSetupHotel,
  _ => field.name,
};
