import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case.dart';
import 'package:catch_live/domain/event_assistance_case_change.dart';
import 'package:catch_live/domain/event_assistance_case_managers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _HelpAction { take, transfer, resolve, decline }

/// What happens with one request for help: someone takes it, or it is done
/// with. The live and the practice sheet share it.
class EventAssistanceHelpForm extends StatefulWidget {
  const EventAssistanceHelpForm({
    super.key,
    required this.item,
    required this.actorUid,
    required this.phase,
    required this.onDone,
    this.options,
    this.submittedDecision,
    this.readOnly,
    this.onDecide,
    this.onRetry,
    this.onReload,
    this.error,
  });
  final EventAssistanceHelpItem item;
  final String actorUid;
  final EventAssistancePhase phase;
  final AssistanceCaseManagerOptions? options;
  final AssistanceCaseDecision? submittedDecision;

  /// Why this host can't decide, when the request itself is still open.
  final String? readOnly;

  /// Null when there is nothing to decide.
  final ValueChanged<AssistanceCaseDecision>? onDecide;
  final VoidCallback? onRetry, onReload;
  final VoidCallback onDone;
  final Object? error;
  @override
  State<EventAssistanceHelpForm> createState() =>
      _EventAssistanceHelpFormState();
}

class _EventAssistanceHelpFormState extends State<EventAssistanceHelpForm> {
  late _HelpAction? _action = switch (widget.submittedDecision) {
    null => null,
    AssistanceCaseResolve() => _HelpAction.resolve,
    AssistanceCaseDecline() => _HelpAction.decline,
    AssistanceCaseTransfer(:final managerUid) =>
      managerUid == widget.actorUid ? _HelpAction.take : _HelpAction.transfer,
  };
  late String? _managerUid = switch (widget.submittedDecision) {
    AssistanceCaseTransfer(:final managerUid) => managerUid,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = widget.item;
    final ready = widget.phase == EventAssistancePhase.ready;
    final saved = widget.phase == EventAssistancePhase.saved;
    final options = widget.options;
    final candidates =
        options?.managers.where((m) => m.uid != widget.actorUid).toList() ??
        const <AssistanceCaseManager>[];
    final named = candidates
        .where(
          (m) =>
              m.displayName != null &&
              candidates.where((c) => c.displayName == m.displayName).length ==
                  1,
        )
        .toList();
    final chosen = named.where((m) => m.uid == _managerUid).firstOrNull;
    final decision = switch (_action) {
      _HelpAction.take => AssistanceCaseDecision.transfer(widget.actorUid),
      _HelpAction.transfer =>
        chosen == null ? null : AssistanceCaseDecision.transfer(chosen.uid),
      _HelpAction.resolve => const AssistanceCaseDecision.resolve(),
      _HelpAction.decline => const AssistanceCaseDecision.decline(),
      null => null,
    };
    final mine = switch (row.assignment) {
      AssistanceCaseAssigned(:final managerUid) =>
        managerUid == widget.actorUid,
      _ => false,
    };
    final readOnly = widget.onDecide != null
        ? null
        : row.assignment == null
        ? row.sourceChanged
              ? l10n.eventAssistanceHelpSourceChanged
              : l10n.eventAssistanceHelpLegacy
        : row.resolution != null
        ? null
        : widget.readOnly ?? l10n.eventAssistanceHelpReadOnly;
    final transferring = _action == _HelpAction.transfer;
    return EventAssistanceDecisionSheet(
      [
        if (row.assignment case final assignment?)
          CatchSection(
            children: [
              CatchFactRow(
                label: l10n.eventAssistanceDeliveryHandling,
                value: helpOwnerLabel(l10n, assignment, options),
              ),
              if (row.resolution case final outcome?)
                CatchFactRow(
                  label: l10n.eventAssistanceHelpOutcome,
                  value: helpResolutionLabel(l10n, outcome),
                ),
            ],
          ),
        if (widget.onDecide != null && !saved)
          CatchSection(
            dividers: CatchSectionPlacement.spaced,
            children: [
              for (final action in _HelpAction.values)
                if (action != _HelpAction.take || !mine || _action == action)
                  CatchChoiceTile(
                    key: ValueKey('help.choose.${action.name}'),
                    variant: CatchChoiceTileVariant.row,
                    contractExemption:
                        'One decision of the help command, which the server '
                        'checks whole.',
                    title: switch (action) {
                      _HelpAction.take => l10n.eventAssistanceHelpTake,
                      _HelpAction.transfer => l10n.eventAssistanceHelpTransfer,
                      _HelpAction.resolve => l10n.eventAssistanceHelpResolve,
                      _HelpAction.decline => l10n.eventAssistanceHelpDecline,
                    },
                    subtitle: switch (action) {
                      _HelpAction.take => l10n.eventAssistanceHelpTakeBody,
                      _HelpAction.transfer =>
                        l10n.eventAssistanceHelpTransferBody,
                      _HelpAction.resolve =>
                        l10n.eventAssistanceHelpResolveBody,
                      _HelpAction.decline => null,
                    },
                    selected: action == _action,
                    onTap: () {
                      if (ready) setState(() => _action = action);
                    },
                  ),
            ],
          ),
        if (transferring && !saved && named.isEmpty)
          CatchNotice.inline(
            tone: CatchNoticeTone.neutral,
            body: candidates.isEmpty
                ? l10n.eventAssistanceHelpNoHosts
                : l10n.eventAssistanceHelpUnnamedHosts,
          ),
        if (transferring && !saved && named.isNotEmpty)
          CatchSection(
            children: [
              CatchChoiceField<String>(
                key: const ValueKey('help.manager'),
                label: l10n.eventAssistanceHelpHost,
                help: named.length == candidates.length
                    ? null
                    : l10n.eventAssistanceHelpUnnamedHosts,
                value: chosen?.uid,
                options: [
                  for (final manager in named)
                    CatchSelectionMenuItem(
                      value: manager.uid,
                      label: manager.displayName!,
                    ),
                ],
                onChanged: (uid) {
                  if (ready) setState(() => _managerUid = uid);
                },
              ),
            ],
          ),
      ],
      title: row.displayName ?? l10n.eventAssistanceHelpUnknownGuest,
      subtitle:
          '${helpCategoryLabel(l10n, row.category)}\n'
          '${helpReceivedLabel(l10n, row.receivedAt)}',
      phase: widget.phase,
      readOnly: readOnly,
      save: widget.onDecide == null
          ? null
          : CatchDockAction(
              key: const ValueKey('help.confirm'),
              label: l10n.eventAssistanceHelpConfirm,
              onPressed: decision == null
                  ? null
                  : () => widget.onDecide!(decision),
            ),
      secondary: transferring && named.isEmpty
          ? CatchDockAction(
              label: l10n.eventAssistanceHelpReload,
              onPressed: widget.onReload,
            )
          : null,
      onRetry: widget.onRetry,
      onReload: widget.onReload,
      onDone: widget.onDone,
      error: widget.error,
      unconfirmed: l10n.eventAssistanceHelpUnconfirmed,
      changed: l10n.eventAssistanceHelpChanged,
    );
  }
}
