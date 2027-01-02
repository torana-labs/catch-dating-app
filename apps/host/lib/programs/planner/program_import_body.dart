import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_difference_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_guest_lines.dart';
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
    this.error,
  });

  /// The journey whose confirmation shows under its row.
  final String? confirmingLegId;
  final bool pending;

  /// Why the last try did not take them out.
  final String? error;
  final ValueChanged<ProgramManifestPartyJourney> onAsk;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
}

/// Guests typed or pasted one per line, and what each line reads as.
@immutable
class HostProgramTypedGuests {
  const HostProgramTypedGuests({
    required this.text,
    required this.lines,
    required this.onChanged,
    this.serverIssues = const [],
  });

  final String text;
  final List<ProgramGuestLine> lines;

  final ValueChanged<String> onChanged;

  /// Lines the server would not add.
  final List<ProgramGuestLine> serverIssues;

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
    this.fileError,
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

  /// Why the last file could not be read, already in words.
  final String? fileError;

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
    final table = this.table;
    final preview = this.preview;
    final committed = this.committed;
    final detach = this.detach;
    final serverIssues = preview?.rowErrors ?? const [];
    final differences = this.differences;
    final settle = onSettle;
    final typed = table == null && committed == null ? this.typed : null;
    final typing = typed?.text.trim().isNotEmpty ?? false;
    final typedIssues = [
      if (typed != null) ...[
        for (final line in typed.lines)
          if (line.issue != null) line,
        ...typed.serverIssues,
      ],
    ];
    return CatchPageBody.sections(lane: CatchPageBodySize.reading, [
      if (committed != null)
        CatchNotice.inline(
          tone: CatchNoticeTone.success,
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
            CatchTextField.paragraph(
              // No contract: each line becomes a guest's own fields.
              key: const ValueKey<String>('host-program-guest-names'),
              label: l10n.hostProgramAddGuestsNames,
              help: l10n.hostProgramAddGuestsNamesHelp,
              lines: 4,
              value: typed.text,
              onChanged: typed.onChanged,
            ),
          ],
        ),
      if (typedIssues.isNotEmpty)
        CatchSection(
          title: l10n.hostProgramImportIssues(count: typedIssues.length),
          children: [
            for (final line in typedIssues)
              CatchFactRow(
                key: ValueKey<String>('host-program-line-${line.number}'),
                label: l10n.hostProgramAddGuestsLine(line: line.number),
                value: programGuestLineIssueText(l10n, line),
              ),
          ],
        ),
      // Typed guests leave no file to show once they are added.
      if (table != null)
        CatchSection(
          children: [
            if (fileError case final error?)
              CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
            CatchFactRow(
              key: const ValueKey<String>('host-programme-import-file'),
              label: table.fileName,
              value: l10n.hostProgramImportRows(count: table.rows.length),
              action: committed == null
                  ? CatchRowEndAction(
                      label: l10n.hostProgramImportChange,
                      onPressed: onPick,
                    )
                  : null,
            ),
          ],
        )
      else if (committed == null && !typing)
        CatchSection(
          title: typed == null ? null : l10n.hostProgramAddGuestsOther,
          children: [
            ?switch (contacts) {
              HostProgramContactsEntry(:final onChoose?) => CatchLinkRow(
                key: const ValueKey<String>('program-guests-phone-import'),
                icon: CatchIcons.phone,
                title: l10n.hostProgramAddGuestsContacts,
                onTap: onChoose,
              ),
              HostProgramContactsEntry(:final failure?, :final onRetry) =>
                CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  title: l10n.hostProgramAddGuestsContacts,
                  body: failure,
                  actions: [
                    CatchNoticeAction.reload(
                      key: const ValueKey<String>(
                        'program-guests-phone-import-retry',
                      ),
                      label: l10n.sharedActionTryAgain,
                      onPressed: onRetry,
                    ),
                  ],
                ),
              _ => null,
            },
            if (fileError case final error?)
              CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
            CatchLinkRow(
              key: const ValueKey<String>('host-programme-import-file'),
              icon: CatchIcons.document,
              title: l10n.hostProgramAddGuestsFile,
              support: l10n.hostProgramImportFileHelp,
              onTap: onPick,
            ),
          ],
        ),
      // Before a file is picked and once it is added: while columns are
      // being matched, the rows of this file come first.
      if (differences != null &&
          settle != null &&
          differences.guests.isNotEmpty &&
          !typing &&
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
              CatchTaskRow(
                key: ValueKey<String>(
                  'host-programme-import-difference-${guest.guestId}',
                ),
                title: guest.displayName,
                support: [
                  for (final field in guest.fields.keys)
                    programGuestFieldLabel(l10n, field),
                ].join(' · '),
                onTap: () => settle(guest),
              ),
          ],
        ),
      if (preview != null && committed == null)
        CatchText(
          l10n.hostProgramImportFound(
            guests: preview.guestsCreated + preview.guestsUpdated,
            households: preview.householdsCreated,
          ),
          variant: CatchTextVariant.displaySm,
        ),
      if (issues.isNotEmpty || serverIssues.isNotEmpty)
        CatchSection(
          title: l10n.hostProgramImportIssues(
            count: issues.length + serverIssues.length,
          ),
          note: l10n.hostProgramImportIssuesNote,
          children: [
            for (final issue in issues)
              CatchFactRow(
                key: ValueKey<String>(
                  'host-programme-import-issue-${issue.index}',
                ),
                label: l10n.hostProgramImportRow(row: issue.index + 1),
                // The one reason a row is left out.
                value: l10n.phoneImportFixName,
              ),
            // A row its journey's travel party blocks offers to take them out
            // of it under its reason, confirmed in place.
            for (final (:index, :message, :partyJourney) in serverIssues) ...[
              CatchFactRow(
                key: ValueKey<String>('host-programme-import-server-$index'),
                label: l10n.hostProgramImportRow(row: index + 1),
                value: message,
              ),
              if (detach != null && partyJourney != null && committed == null)
                if (detach.confirmingLegId != partyJourney.legId)
                  CatchLinkRow(
                    key: ValueKey<String>(
                      'host-programme-import-detach-$index',
                    ),
                    title: l10n.hostProgramImportDetach,
                    onTap: () => detach.onAsk(partyJourney),
                  )
                else ...[
                  if (detach.error case final error?)
                    CatchNotice.inline(
                      tone: CatchNoticeTone.danger,
                      body: error,
                    ),
                  CatchNotice.inline(
                    key: ValueKey<String>(
                      'host-programme-import-detach-confirm-$index',
                    ),
                    tone: CatchNoticeTone.warning,
                    title: l10n.hostProgramImportDetachTitle,
                    body: l10n.hostProgramImportDetachBody,
                    actions: [
                      CatchNoticeAction(
                        key: const ValueKey<String>(
                          'host-programme-import-detach-yes',
                        ),
                        label: l10n.hostProgramImportDetachConfirm,
                        status: detach.pending
                            ? CatchButtonStatus.loading
                            : CatchButtonStatus.idle,
                        onPressed: detach.onConfirm,
                      ),
                      CatchNoticeAction(
                        key: const ValueKey<String>(
                          'host-programme-import-detach-no',
                        ),
                        label: l10n.hostProgramImportDetachKeep,
                        onPressed: detach.onCancel,
                      ),
                    ],
                  ),
                ],
            ],
          ],
        ),
      if (table != null && committed == null)
        CatchSection(
          title: l10n.hostProgramImportColumns,
          dividers: CatchSectionPlacement.none,
          children: [
            for (final field in hostProgramImportFields)
              CatchChoiceField<int>(
                key: ValueKey<String>('host-programme-import-${field.name}'),
                label: programImportFieldLabel(l10n, field),
                value: mapping[field] ?? -1,
                options: [
                  CatchSelectionMenuItem(
                    value: -1,
                    label: l10n.hostProgramImportSkip,
                  ),
                  for (final (column, header) in table.headers.indexed)
                    CatchSelectionMenuItem(value: column, label: header),
                ],
                onChanged: (column) =>
                    onMap(field, column == -1 ? null : column),
              ),
          ],
        ),
    ]);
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
