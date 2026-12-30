import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_difference_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_guest_lines.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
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

/// Guests typed or pasted one per line, and what each line reads as.
@immutable
class HostProgramTypedGuests {
  const HostProgramTypedGuests({
    required this.controller,
    required this.lines,
    required this.onChanged,
    this.serverIssues = const [],
    this.enabled = true,
  });

  final TextEditingController controller;
  final List<ProgramGuestLine> lines;
  final ValueChanged<String> onChanged;

  /// Lines the server would not add.
  final List<ProgramGuestLine> serverIssues;

  /// False while the guests are being added.
  final bool enabled;

  bool get hasIssues =>
      serverIssues.isNotEmpty || lines.any((line) => line.issue != null);

  /// Every line can be added.
  bool get ready => lines.isNotEmpty && !hasIssues;
}

/// Choosing guests from the phone, offered beside the file. Either
/// [onChoose] opens the contacts, or [failure] says why access could not be
/// read and [onRetry] reads it again.
@immutable
class HostProgramContactsEntry {
  const HostProgramContactsEntry.open(VoidCallback this.onChoose)
    : failure = null,
      onRetry = null;
  const HostProgramContactsEntry.failed(
    String this.failure, {
    required VoidCallback this.onRetry,
  }) : onChoose = null;

  final VoidCallback? onChoose;
  final String? failure;
  final VoidCallback? onRetry;
}

/// Adding guests in one place: type or paste names, choose phone contacts,
/// or pick a file. Once one is under way the others step aside. A file shows
/// how many guests and households the check found, what each column is, and
/// the rows that need a look.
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
    this.typed,
    this.contacts,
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

  /// Null hides typing names.
  final HostProgramTypedGuests? typed;

  /// Null when this viewer cannot choose phone contacts for this program.
  final HostProgramContactsEntry? contacts;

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
    final typed = table == null && committed == null ? this.typed : null;
    final typing = typed?.controller.text.trim().isNotEmpty ?? false;
    final typedIssues = [
      if (typed != null) ...[
        for (final line in typed.lines)
          if (line.issue != null) line,
        ...typed.serverIssues,
      ],
    ];
    // Typed guests leave no file to show once they are added.
    final showFile = table != null || (committed == null && !typing);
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
        if (typed != null)
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchField.input(
                key: const ValueKey<String>('host-program-guest-names'),
                copy: copy,
                title: l10n.hostProgramAddGuestsNames,
                helperText: l10n.hostProgramAddGuestsNamesHelp,
                contractExemption:
                    'Guests typed one per line; each becomes a manifest row.',
                controller: typed.controller,
                states: {if (!typed.enabled) WidgetState.disabled},
                minLines: 4,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.words,
                onChanged: typed.onChanged,
              ),
            ],
          ),
        if (CatchFilled.of(typedIssues.take(20).toList()) case final shown?)
          CatchSection(
            title: l10n.hostProgramImportIssues(count: typedIssues.length),
            children: [
              for (final line in shown)
                CatchIndexRow(
                  key: ValueKey<String>('host-program-line-${line.number}'),
                  marker: CatchIndexRowTone.warning,
                  title: l10n.hostProgramAddGuestsLine(line: line.number),
                  subtitle: programGuestLineIssueText(l10n, line),
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
        if (showFile)
          CatchSection(
            title: typed == null ? null : l10n.hostProgramAddGuestsOther,
            children: [
              if (table == null)
                switch (contacts) {
                  HostProgramContactsEntry(:final onChoose?) => CatchIndexRow(
                    key: const ValueKey<String>('program-guests-phone-import'),
                    icon: CatchIcons.phone,
                    title: l10n.hostProgramAddGuestsContacts,
                    onTap: onChoose,
                    end: const CatchRowEnd.opens(),
                  ),
                  HostProgramContactsEntry(:final failure?, :final onRetry) =>
                    CatchIndexRow(
                      icon: CatchIcons.phone,
                      title: l10n.hostProgramAddGuestsContacts,
                      subtitle: failure,
                      onTap: null,
                      end: CatchRowEnd.action(
                        key: const ValueKey<String>(
                          'program-guests-phone-import-retry',
                        ),
                        label: l10n.sharedActionTryAgain,
                        onPressed: onRetry,
                      ),
                    ),
                  _ => null,
                },
              CatchIndexRow(
                key: const ValueKey<String>('host-programme-import-file'),
                icon: CatchIcons.document,
                title: table?.fileName ?? l10n.hostProgramAddGuestsFile,
                subtitle: table == null
                    ? l10n.hostProgramImportFileHelp
                    : l10n.hostProgramImportRows(count: table.rows.length),
                end: table == null
                    ? const CatchRowEnd.opens()
                    : CatchRowEnd.action(
                        label: l10n.hostProgramImportChange,
                        onPressed: committed == null ? onPick : null,
                      ),
                onTap: table == null ? onPick : null,
              ),
            ].nonNulls.toList(),
          ),
        // Before a file is picked and once it is added: while columns are
        // being matched, the rows of this file come first.
        if (differences != null &&
            settle != null &&
            !typing &&
            (table == null || committed != null))
          if (CatchFilled.of(differences.guests) case final guests?)
            CatchSection(
              title: l10n.hostProgramImportDifferences(
                count: differences.guests.length,
              ),
              note: differences.truncated
                  ? l10n.hostProgramImportDifferencesMore
                  : l10n.hostProgramImportDifferencesNote,
              children: [
                for (final guest in guests)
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
          if (CatchFilled.of(hostProgramImportFields) case final fields?)
            CatchSection(
              title: l10n.hostProgramImportColumns,
              dividers: CatchSectionPlacement.none,
              children: [
                for (final field in fields)
                  CatchField.select(
                    key: ValueKey<String>(
                      'host-programme-import-${field.name}',
                    ),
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
          if (CatchFilled.of(<Widget>[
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
                        wrap: true,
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
              ])
              case final rows?)
            CatchSection(
              title: l10n.hostProgramImportIssues(
                count: issues.length + serverIssues.length,
              ),
              note: l10n.hostProgramImportIssuesNote,
              children: [...rows],
            ),
        ],
      ],
    );
  }
}

/// What to change on a typed line, in words. A line with no issue of its own
/// is one the server matched to somebody already on the list.
String programGuestLineIssueText(
  AppLocalizations l10n,
  ProgramGuestLine line,
) => switch (line.issue) {
  ProgramGuestLineIssue.noName => l10n.hostProgramAddGuestsNoName,
  ProgramGuestLineIssue.phoneCountryCode =>
    l10n.hostProgramAddGuestsCountryCode(phone: line.detail ?? ''),
  ProgramGuestLineIssue.unreadPart => l10n.hostProgramAddGuestsUnread(
    text: line.detail ?? '',
  ),
  ProgramGuestLineIssue.nameTooLong => l10n.hostProgramAddGuestsLongName,
  ProgramGuestLineIssue.repeated => l10n.hostProgramAddGuestsRepeated(
    name: line.name,
  ),
  ProgramGuestLineIssue.tooMany => l10n.hostProgramAddGuestsTooMany,
  ProgramGuestLineIssue.alreadyListed ||
  null => l10n.hostProgramAddGuestsListed(name: line.name),
};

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
