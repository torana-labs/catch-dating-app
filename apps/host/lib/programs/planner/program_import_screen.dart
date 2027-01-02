import 'dart:async';

import 'package:catch_audience/data/host_roster_file_parser.dart';
import 'package:catch_audience/data/host_roster_file_service.dart';
import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_body.dart';
import 'package:catch_host_app/programs/planner/program_import_detach_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_differences_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_difference_sheet.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/program_snapshot_reader.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/phone_import_access.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_guest_lines.dart';
import 'package:catch_programmes/domain/program_manifest_mapper.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Adding guests (RbHostProgramImport), the one place for it: type or paste
/// names, choose phone contacts, or pick a CSV or XLSX. Adding never sends
/// a guest anything.
///
/// Typed names are checked and added in one tap; a line that needs a change
/// says so and nothing is added until it has one. Phone contacts open their
/// own review. A file maps its columns, is checked, then added. Check runs
/// `importProgramManifest` in preview mode and Add in commit mode, each with
/// its own operation id (the receipt hash includes the mode), then refreshes
/// the program and its guest list. Guests an earlier
/// list described differently wait here for someone to say which is right.
class HostProgramImportScreen extends ConsumerStatefulWidget {
  const HostProgramImportScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramImportScreen> createState() =>
      _HostProgramImportScreenState();
}

class _HostProgramImportScreenState
    extends ConsumerState<HostProgramImportScreen> {
  HostRosterTable? _table;
  Map<ProgramManifestField, int?> _mapping = const {};
  ProgramManifestImportResult? _preview;
  ProgramManifestImportResult? _committed;

  /// Why the check or the add failed, said over its button.
  Object? _error;

  /// Why the file could not be read, said over the row that picks one.
  Object? _fileError;
  bool _pending = false;
  String _names = '';

  /// Typed lines the server would not add; cleared by the next change.
  List<ProgramGuestLine> _refused = const [];

  /// The party-blocked journey whose Detach awaits confirmation.
  ProgramManifestPartyJourney? _confirming;

  ProgramManifestMappedRows get _mapped {
    final table = _table;
    if (table == null) {
      return const ProgramManifestMappedRows(rows: [], rowIssues: []);
    }
    return mapProgramManifestRows(
      headers: table.headers,
      rows: table.rows,
      mapping: {
        for (final entry in _mapping.entries)
          if (entry.value != null) entry.key: entry.value!,
      },
    );
  }

  /// Checks the typed guests, then adds them when every line can be added.
  /// The server has the last word: the list may have changed meanwhile.
  Future<void> _addTyped(List<ProgramGuestLine> lines) async {
    // Closes the keyboard: a name typed now would not be added.
    FocusManager.instance.primaryFocus?.unfocus();
    final rows = [for (final line in lines) line.toManifestRow()];
    await _run('preview', rows: rows);
    final checked = _preview;
    if (!mounted || checked == null) return;
    if (checked.rowErrors.isNotEmpty) {
      setState(() {
        _preview = null;
        _refused = [
          for (final issue in checked.rowErrors)
            if (issue.index < lines.length) lines[issue.index],
        ];
      });
      return;
    }
    await _run('commit', rows: rows);
    // A failed add starts again from the check.
    if (mounted && _committed == null) setState(() => _preview = null);
  }

  Future<void> _pick() async {
    setState(() {
      _error = null;
      _fileError = null;
      _preview = null;
      _committed = null;
      _confirming = null;
    });
    try {
      final picked = await ref
          .read(hostRosterFileServiceProvider)
          .pickRosterFile();
      if (picked == null || !mounted) return;
      final table = parseHostRosterFile(
        fileName: picked.name,
        bytes: picked.bytes,
      );
      setState(() {
        _table = table;
        _mapping = suggestProgramManifestMapping(table.headers);
      });
    } on Object catch (error) {
      if (mounted) setState(() => _fileError = error);
    }
  }

  Future<void> _run(String mode, {List<Map<String, Object?>>? rows}) async {
    final manifest = rows ?? _mapped.rows;
    if (manifest.isEmpty) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async:_HostProgramImportScreenState._run:await:programWorkspaceControllerProvider.importManifest watch CAT156 -- The workspace controller imports the manifest; the widget keeps the dry-run result, pending flag and error to draw the preview. Move them into a generated import controller in the CAT156 migration.
      final result = await ref
          .read(programWorkspaceControllerProvider.notifier)
          .importManifest(
            programId: widget.programId,
            mode: mode,
            clientOperationId:
                'manifest_${mode}_${DateTime.now().microsecondsSinceEpoch}',
            rows: manifest,
          );
      if (mode == 'commit') {
        refreshHostProgramIn(container, widget.programId);
        container
            .read(hostProgramImportDifferenceCommandsProvider.notifier)
            .recheck(widget.programId);
      }
      if (!mounted) return;
      setState(() {
        if (mode == 'preview') {
          _preview = result;
        } else {
          _committed = result;
        }
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  /// Detaches [journey] from its travel party, then checks the list again
  /// so the row it blocked clears. A failure shows over the
  /// question, which stays open.
  Future<void> _detach(ProgramManifestPartyJourney journey) async {
    if (ref.read(HostProgramImportDetachCommands.detachMutation).isPending) {
      return;
    }
    try {
      await HostProgramImportDetachCommands.detachMutation.run(
        ref,
        (tx) => tx
            .get(hostProgramImportDetachCommandsProvider.notifier)
            .detach(programId: widget.programId, journey: journey),
      );
    } on Object {
      return; // The mutation's error shows over the question.
    }
    if (!mounted) return;
    setState(() => _confirming = null);
    await _run('preview');
  }

  /// Asks which of [guest]'s details are right. The sheet stays open until
  /// the answers are saved, and says why if they are not.
  Future<void> _settle(ProgramGuestDifference guest) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final mutation = HostProgramImportDifferenceCommands.settleMutation;
    // What another guest's answers could not save is not about this one.
    mutation.reset(container);
    await showCatchBottomSheet<void>(
      context: context,
      builder: (sheet) => Consumer(
        builder: (_, ref, _) => HostProgramGuestDifferenceSheet(
          guest: guest,
          saving: ref.watch(mutation).isPending,
          error: switch (failedMutationError(ref.watch(mutation))) {
            final error? => appErrorMessage(
              error,
              l10n: context.l10n,
              context: AppErrorContext.event,
            ),
            null => null,
          },
          onSave: (choices) =>
              unawaited(_saveSettled(sheet, container, guest, choices)),
        ),
      ),
    );
  }

  Future<void> _saveSettled(
    BuildContext sheet,
    ProviderContainer container,
    ProgramGuestDifference guest,
    Map<ProgramGuestField, ProgramGuestFieldOption> choices,
  ) async {
    try {
      await HostProgramImportDifferenceCommands.settleMutation.run(
        container,
        (tx) => tx
            .get(hostProgramImportDifferenceCommandsProvider.notifier)
            .settle(
              programId: widget.programId,
              guest: guest,
              choices: choices,
            ),
      );
    } on Object {
      return; // The mutation's error shows in the sheet.
    }
    // Closed by hand meanwhile: a pop would take the page under it.
    if (sheet.mounted && (ModalRoute.isCurrentOf(sheet) ?? false)) {
      Navigator.of(sheet).pop();
    }
  }

  /// Choose phone contacts, for a manager of a live wedding whose access
  /// was just read; a failed read offers another try.
  HostProgramContactsEntry? _contacts(OrganizerProgramSettings? program) {
    if (program == null ||
        program.kind != ProgramKind.wedding ||
        program.status == ProgramStatus.archived) {
      return null;
    }
    final provider = programWorkEntryProvider(widget.programId, null);
    final access = ref.watch(provider);
    if (hostProgramCanImportPhoneContacts(
      access,
      program,
      ref.watch(appClockProvider).now(),
    )) {
      return HostProgramContactsEntry.open(
        () => context.pushNamed(
          Routes.hostWorkPhoneImportScreen.name,
          pathParameters: {'programId': widget.programId},
        ),
      );
    }
    return switch (access) {
      AsyncValue(isLoading: false, :final error?)
          when error is! PermissionException &&
              error is! SignInRequiredException &&
              error is! DocumentNotFoundException =>
        HostProgramContactsEntry.failed(
          appErrorMessage(
            error,
            l10n: context.l10n,
            context: AppErrorContext.event,
          ),
          onRetry: () => ref.invalidate(provider),
        ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(hostProgramControllerProvider(widget.programId));
    final mapped = _mapped;
    final typing = _table == null && _committed == null;
    final typed = HostProgramTypedGuests(
      text: _names,
      lines: typing
          ? readProgramGuestLines(
              _names,
              existingNames: [
                for (final guest
                    in state.guests?.guests ?? const <ProgramGuestRow>[])
                  guest.displayName,
              ],
            )
          : const [],
      serverIssues: _refused,
      onChanged: (text) => setState(() {
        _names = text;
        _refused = const [];
      }),
    );
    final preview = _preview;
    final committed = _committed;
    final error = _error;
    final canDetach = ref.watch(
      hostProgramImportCanDetachProvider(widget.programId),
    );
    final detaching = ref.watch(HostProgramImportDetachCommands.detachMutation);
    String words(Object error) =>
        appErrorMessage(error, l10n: l10n, context: AppErrorContext.event);
    final confirming = _confirming;
    void close() => hostWorkspaceDone(context);
    return CatchRoot(
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-import-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(
            label: l10n.hostProgramCreateClose,
            close: true,
          ),
          kicker: state.program?.title,
          title: l10n.hostProgramAddGuests,
        ),
        dock: CatchDock(
          header: error == null
              ? null
              : CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: words(error),
                ),
          primary: committed != null
              ? CatchDockAction(
                  label: l10n.hostProgramImportBack,
                  onPressed: close,
                )
              : _table == null
              ? CatchDockAction(
                  label: typed.ready
                      ? l10n.hostProgramImportAdd(count: typed.lines.length)
                      : l10n.hostProgramAddGuests,
                  loading: _pending,
                  onPressed: !typed.ready
                      ? null
                      : () => unawaited(_addTyped(typed.lines)),
                )
              : preview == null
              ? CatchDockAction(
                  label: l10n.hostProgramImportCheck,
                  loading: _pending,
                  onPressed: mapped.rows.isEmpty
                      ? null
                      : () => unawaited(_run('preview')),
                )
              : CatchDockAction(
                  label: l10n.hostProgramImportAdd(
                    count: preview.guestsCreated + preview.guestsUpdated,
                  ),
                  loading: _pending,
                  onPressed: () => unawaited(_run('commit')),
                ),
          secondary: committed != null
              ? null
              : CatchDockAction(
                  label: l10n.hostProgramCreateCancel,
                  onPressed: close,
                ),
        ),
        body: HostProgramImportBody(
          table: _table,
          mapping: _mapping,
          // Typed guests are checked and added in one go.
          preview: _table == null ? null : preview,
          committed: committed,
          issues: mapped.rowIssues,
          differences: ref.watch(
            hostProgramImportDifferencesProvider(widget.programId),
          ),
          onSettle: (guest) => unawaited(_settle(guest)),
          typed: typed,
          contacts: _contacts(state.program),
          fileError: switch (_fileError) {
            final error? => words(error),
            null => null,
          },
          onPick: () => unawaited(_pick()),
          onMap: (field, column) => setState(() {
            _mapping = {..._mapping, field: column};
            _preview = null;
            _confirming = null;
          }),
          detach: canDetach
              ? HostProgramImportDetach(
                  confirmingLegId: confirming?.legId,
                  pending: detaching.isPending || _pending,
                  error: switch (failedMutationError(detaching)) {
                    final error? => words(error),
                    null => null,
                  },
                  onAsk: (journey) {
                    if (detaching.isPending) return;
                    HostProgramImportDetachCommands.detachMutation.reset(ref);
                    setState(() => _confirming = journey);
                  },
                  onConfirm: () {
                    if (confirming != null) unawaited(_detach(confirming));
                  },
                  onCancel: () => setState(() => _confirming = null),
                )
              : null,
        ),
      ),
    );
  }
}

/// Whether a fresh, uncached work-access read lets this manager import
/// phone contacts into [program]: the read must be settled (not loading or
/// refreshing), name the same program and organizer, and pass
/// [canImportWeddingPhoneContacts]. Staff use their own Work route.
bool hostProgramCanImportPhoneContacts(
  AsyncValue<ProgramReadView<ProgramWorkAccess>> read,
  OrganizerProgramSettings program,
  DateTime now,
) {
  if (read.isLoading || read.hasError || !read.hasValue) return false;
  final view = read.requireValue;
  final access = view.value;
  return view.snapshotAt == null &&
      access.programId == program.programId &&
      access.organizerId == program.organizerId &&
      access.isManager &&
      canImportWeddingPhoneContacts(access, now);
}
