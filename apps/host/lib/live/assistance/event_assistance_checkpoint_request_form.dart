import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_visits_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_assistance_checkpoint_request.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _RequestField { reason }

final _requestLimits = <Object, CatchFieldLimits>{
  _RequestField.reason: CatchContractConstraints
      .setEventAssistanceCheckpointCloseoutCallablePayloadCommandPayloadReason
      .limits,
};

/// Ends the check someone asked for, opens it again, or asks somebody else.
/// Closing it never says that anyone arrived.
class EventAssistanceCheckpointRequestForm extends StatefulWidget {
  const EventAssistanceCheckpointRequestForm({
    super.key,
    required this.contextMessage,
    required this.request,
    required this.eligibility,
    required this.canClose,
    required this.canReopen,
    required this.phase,
    required this.onConfirm,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.submittedDecision,
    this.error,
    this.observationSummary,
    this.checkpointLabel,
    this.members = const [],
    this.guestNames = const {},
    this.reviewableGuestIds = const {},
    this.onReviewGuest,
    this.reporterOptions,
    this.canReassign = false,
  });
  final String contextMessage;
  final AssistanceCheckpointRequest? request;
  final AssistanceCheckpointCloseoutEligibility? eligibility;
  final bool canClose, canReopen;
  final bool canReassign;
  final AssistanceCheckpointReporterOptions? reporterOptions;
  final EventAssistancePhase phase;
  final CheckpointRequestDecision? submittedDecision;
  final Object? error;
  final String? observationSummary, checkpointLabel;
  final List<AssistanceCheckpointMember> members;
  final Map<String, String> guestNames;
  final Set<String> reviewableGuestIds;
  final ValueChanged<String>? onReviewGuest;
  final ValueChanged<CheckpointRequestDecision> onConfirm;
  final VoidCallback onRetry, onReload, onDone;
  @override
  State<EventAssistanceCheckpointRequestForm> createState() =>
      _EventAssistanceCheckpointRequestFormState();
}

class _EventAssistanceCheckpointRequestFormState
    extends State<EventAssistanceCheckpointRequestForm> {
  late String _reason = widget.submittedDecision?.reason ?? '';
  late bool _reassigning =
      widget.submittedDecision is ReassignCheckpointReporter;
  late String? _reporterId = switch (widget.submittedDecision) {
    ReassignCheckpointReporter(:final reporterId) => reporterId,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = widget.phase == EventAssistancePhase.ready;
    final saved = widget.phase == EventAssistancePhase.saved;
    final request = widget.request;
    final options = widget.reporterOptions;
    final others =
        options?.reporters
            .where((r) => r.operatorId != request?.responsibleOperatorId)
            .toList() ??
        const <AssistanceCheckpointReporterCandidate>[];
    final named = others
        .where(
          (r) => r.displayName != null || r.operatorId == options?.actorUid,
        )
        .toList();
    final reason = _reason.trim();
    final validReason = reason.isNotEmpty && reason.length <= 500;
    final reopening =
        widget.submittedDecision is ReopenCheckpointRequest ||
        widget.submittedDecision == null && widget.canReopen;
    final deciding =
        _reassigning ||
        widget.canClose ||
        widget.canReopen ||
        widget.submittedDecision != null;
    return CatchFormScope(
      limits: _requestLimits,
      child: EventAssistanceDecisionSheet(
        [
          CatchSection(
            footer: CatchText(
              [
                ?assistanceCheckpointRequestCopy(l10n, request),
                if (request?.state ==
                    AssistanceCheckpointRequestState.discrepancy)
                  l10n.eventAssistanceCheckpointDue(
                    deadline: assistanceCheckpointDeadline(request!),
                  ),
                l10n.eventAssistanceCheckpointRequestBody,
              ].join(' '),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            children: [
              if (widget.observationSummary case final summary?)
                CatchFactRow(
                  label:
                      widget.checkpointLabel ??
                      l10n.eventAssistanceCheckpointTitle,
                  value: summary,
                ),
              if (request != null)
                CatchFactRow(
                  label: l10n.eventAssistanceCheckpointReporterLabel,
                  value: checkpointReporterName(
                    l10n,
                    options,
                    request.responsibleOperatorId,
                  ),
                ),
            ],
          ),
          if (ready && widget.members.any((m) => !m.accountedFor))
            EventAssistanceCheckpointVisitsSection(
              members: widget.members,
              names: widget.guestNames,
              reviewableGuestIds: widget.reviewableGuestIds,
              onReview: widget.onReviewGuest,
            ),
          if (_reassigning && !saved && named.isEmpty)
            CatchNotice.inline(
              tone: CatchNoticeTone.neutral,
              body: others.isEmpty
                  ? l10n.eventAssistanceCheckpointReporterEmpty
                  : l10n.eventAssistanceCheckpointReporterUnnamed,
            )
          else if (deciding && !saved)
            CatchSection(
              // What is sent again, once nobody knows whether it was saved.
              title: ready || _reassigning
                  ? null
                  : reopening
                  ? l10n.eventAssistanceCheckpointRequestReopen
                  : l10n.eventAssistanceCheckpointRequestClose,
              footer: ready && widget.canClose && !_reassigning
                  ? CatchText(
                      l10n.eventAssistanceCheckpointRequestReady,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    )
                  : null,
              children: [
                if (_reassigning && named.isNotEmpty)
                  CatchChoiceField<String>(
                    key: const ValueKey('checkpoint.request.reporter'),
                    label: l10n.eventAssistanceCheckpointReporterLabel,
                    help: [
                      l10n.eventAssistanceCheckpointReporterBody,
                      if (named.length != others.length)
                        l10n.eventAssistanceCheckpointReporterUnnamed,
                    ].join(' '),
                    value: _reporterId,
                    options: [
                      for (final reporter in named)
                        CatchSelectionMenuItem(
                          value: reporter.operatorId,
                          label: checkpointReporterName(
                            l10n,
                            options,
                            reporter.operatorId,
                          ),
                        ),
                    ],
                    onChanged: (id) {
                      if (ready) setState(() => _reporterId = id);
                    },
                  ),
                CatchTextField.paragraph(
                  key: const ValueKey('checkpoint.request.reason'),
                  field: _RequestField.reason,
                  label: l10n.eventAssistanceCheckpointRequestReason,
                  value: _reason,
                  onChanged:
                      ready || widget.phase == EventAssistancePhase.submitting
                      ? (value) {
                          if (ready) setState(() => _reason = value);
                        }
                      : null,
                ),
              ],
            ),
        ],
        title: l10n.eventAssistanceCheckpointRequestTitle,
        subtitle: widget.contextMessage,
        phase: widget.phase,
        readOnly: deciding ? null : _whyClosed(l10n),
        reloads: true,
        save: _reassigning
            ? CatchDockAction(
                key: const ValueKey('checkpoint.request.reassign'),
                label: l10n.eventAssistanceCheckpointReporterSave,
                onPressed: validReason && _reporterId != null
                    ? () => widget.onConfirm(
                        ReassignCheckpointReporter(
                          reporterId: _reporterId!,
                          reason: _reason,
                        ),
                      )
                    : null,
              )
            : reopening
            ? CatchDockAction(
                key: const ValueKey('checkpoint.request.reopen'),
                label: l10n.eventAssistanceCheckpointRequestReopen,
                onPressed: validReason
                    ? () => widget.onConfirm(ReopenCheckpointRequest(_reason))
                    : null,
              )
            : CatchDockAction(
                key: const ValueKey('checkpoint.request.close'),
                label: l10n.eventAssistanceCheckpointRequestClose,
                onPressed: validReason
                    ? () => widget.onConfirm(CloseCheckpointRequest(_reason))
                    : null,
              ),
        secondary: widget.canReassign && options != null
            ? CatchDockAction(
                key: const ValueKey('checkpoint.request.changeReporter'),
                label: _reassigning
                    ? l10n.eventAssistanceCheckpointReporterCancel
                    : l10n.eventAssistanceCheckpointRequestReassign,
                onPressed: () => setState(() {
                  _reassigning = !_reassigning;
                  _reporterId = null;
                }),
              )
            : null,
        onRetry: widget.onRetry,
        onReload: widget.onReload,
        onDone: widget.onDone,
        error: widget.error,
        retryLabel: l10n.eventAssistanceCheckpointRequestRetry,
        unconfirmed: l10n.eventAssistanceCheckpointRequestUnconfirmed,
        changed: l10n.eventAssistanceCheckpointChanged,
      ),
    );
  }

  /// Why this host can neither close the check nor open it again.
  String _whyClosed(AppLocalizations l10n) {
    if (widget.request == null) {
      return l10n.eventAssistanceCheckpointRequestMissing;
    }
    return switch (widget.eligibility) {
      null => l10n.eventAssistanceCheckpointRequestUnknown,
      AssistanceCheckpointCloseoutReady() =>
        l10n.eventAssistanceCheckpointRequestAuthority,
      AssistanceCheckpointCloseoutUnavailable(:final reason) =>
        switch (reason) {
          AssistanceCheckpointCloseoutUnavailableReason.sourceUnavailable =>
            l10n.eventAssistanceCheckpointSetupChanged,
          AssistanceCheckpointCloseoutUnavailableReason.reportMissing =>
            l10n.eventAssistanceCheckpointRequestReportFirst,
          AssistanceCheckpointCloseoutUnavailableReason.reportComplete =>
            l10n.eventAssistanceCheckpointComplete,
          AssistanceCheckpointCloseoutUnavailableReason.unresolvedMembers =>
            l10n.eventAssistanceCheckpointRequestResolveFirst,
          AssistanceCheckpointCloseoutUnavailableReason.alreadyClosed =>
            l10n.eventAssistanceCheckpointRequestAuthority,
        },
    };
  }
}

String checkpointReporterName(
  AppLocalizations l10n,
  AssistanceCheckpointReporterOptions? options,
  String id,
) {
  if (id == options?.actorUid) return l10n.eventAssistanceGroupYou;
  for (final reporter
      in options?.reporters ?? <AssistanceCheckpointReporterCandidate>[]) {
    if (reporter.operatorId == id && reporter.displayName != null) {
      return reporter.displayName!;
    }
  }
  return l10n.eventAssistanceCheckpointReporterUnknown;
}
