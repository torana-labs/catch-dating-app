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
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_manifest_mapper.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Adding the guest list (RbHostProgramImport): pick a CSV or XLSX, map
/// its columns, check it, then add it.
///
/// Check runs `importProgramManifest` in preview mode and Add in commit
/// mode, each with its own operation id (the receipt hash includes the
/// mode), then refreshes the program and its guest list. Guests an earlier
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
  Object? _error;
  bool _pending = false;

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

  Future<void> _pick() async {
    setState(() {
      _error = null;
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
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _run(String mode) async {
    final mapped = _mapped;
    if (mapped.rows.isEmpty) return;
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
            rows: mapped.rows,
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
  /// so the row it blocked clears. A failure shows as a notice and keeps
  /// the confirmation open.
  Future<void> _detach(ProgramManifestPartyJourney journey) async {
    try {
      await HostProgramImportDetachCommands.detachMutation.run(
        ref,
        (tx) => tx
            .get(hostProgramImportDetachCommandsProvider.notifier)
            .detach(programId: widget.programId, journey: journey),
      );
    } on Object {
      // The mutation's error shows as a notice.
      return;
    }
    if (!mounted) return;
    setState(() => _confirming = null);
    await _run('preview');
  }

  /// Asks which of [guest]'s details are right. The sheet stays open until
  /// the answers are saved; a failure shows as a notice.
  Future<void> _settle(ProgramGuestDifference guest) async {
    final container = ProviderScope.containerOf(context, listen: false);
    await showCatchBottomSheet<void>(
      context: context,
      builder: (sheet) => Consumer(
        builder: (_, ref, _) => HostProgramGuestDifferenceSheet(
          guest: guest,
          saving: ref
              .watch(HostProgramImportDifferenceCommands.settleMutation)
              .isPending,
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
      return; // The mutation's error shows as a notice.
    }
    // Closed by hand meanwhile: a pop would take the page under it.
    if (sheet.mounted && (ModalRoute.isCurrentOf(sheet) ?? false)) {
      Navigator.of(sheet).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = ref
        .watch(hostProgramControllerProvider(widget.programId))
        .program
        ?.title;
    final mapped = _mapped;
    final preview = _preview;
    final committed = _committed;
    final error = _error;
    final canDetach = ref.watch(
      hostProgramImportCanDetachProvider(widget.programId),
    );
    final detaching = ref
        .watch(HostProgramImportDetachCommands.detachMutation)
        .isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostProgramImportDetachCommands.detachMutation,
        HostProgramImportDifferenceCommands.settleMutation,
      ],
      errorContext: AppErrorContext.event,
    );
    final confirming = _confirming;
    void close() => context.canPop() ? context.pop() : null;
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
          kicker: title,
          title: l10n.hostProgramImportTitle,
        ),
        dock: CatchDock(
          primary: committed != null
              ? CatchDockAction(
                  label: l10n.hostProgramImportBack,
                  onPressed: close,
                )
              : preview == null
              ? CatchDockAction(
                  label: l10n.hostProgramImportCheck,
                  loading: _pending,
                  onPressed: _pending || mapped.rows.isEmpty
                      ? null
                      : () => unawaited(_run('preview')),
                )
              : CatchDockAction(
                  label: l10n.hostProgramImportAdd(
                    count: preview.guestsCreated + preview.guestsUpdated,
                  ),
                  loading: _pending,
                  onPressed: _pending ? null : () => unawaited(_run('commit')),
                ),
          secondary: committed != null
              ? null
              : CatchDockAction(
                  label: l10n.hostProgramCreateCancel,
                  onPressed: _pending ? null : close,
                ),
        ),
        body: HostProgramImportBody(
          table: _table,
          mapping: _mapping,
          preview: preview,
          committed: committed,
          issues: mapped.rowIssues,
          differences: ref.watch(
            hostProgramImportDifferencesProvider(widget.programId),
          ),
          onSettle: (guest) => unawaited(_settle(guest)),
          error: error == null
              ? null
              : appErrorMessage(
                  error,
                  l10n: l10n,
                  context: AppErrorContext.event,
                ),
          onPick: () => unawaited(_pick()),
          onMap: (field, column) => setState(() {
            _mapping = {..._mapping, field: column};
            _preview = null;
            _confirming = null;
          }),
          detach: canDetach
              ? HostProgramImportDetach(
                  confirmingLegId: confirming?.legId,
                  pending: detaching || _pending,
                  onAsk: (journey) => setState(() => _confirming = journey),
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
