import 'package:catch_dating_app/contexts/live/domain/event_assistance_checkpoint.dart';
import 'package:catch_dating_app/contexts/live/domain/event_assistance_checkpoint_request.dart';
import 'package:catch_dating_app/event_success/presentation/event_assistance_checkpoint_section.dart';
import 'package:catch_dating_app/event_success/presentation/event_assistance_checkpoint_visits_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

/// Closing a request resolves the obligation, without inventing arrival evidence.
class EventAssistanceCheckpointRequestSection extends StatefulWidget {
  const EventAssistanceCheckpointRequestSection({
    super.key,
    required this.reviewIdentity,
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
  final Object reviewIdentity;
  final String contextMessage;
  final AssistanceCheckpointRequest? request;
  final AssistanceCheckpointCloseoutEligibility? eligibility;
  final bool canClose, canReopen;
  final bool canReassign;
  final AssistanceCheckpointReporterOptions? reporterOptions;
  final EventAssistanceCheckpointPhase phase;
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
  State<EventAssistanceCheckpointRequestSection> createState() =>
      _EventAssistanceCheckpointRequestSectionState();
}

class _EventAssistanceCheckpointRequestSectionState
    extends State<EventAssistanceCheckpointRequestSection> {
  final _reason = TextEditingController();
  bool _choosingReporter = false;
  String? _reporterId;
  @override
  void initState() {
    super.initState();
    _reason.text = widget.submittedDecision?.reason ?? '';
  }

  @override
  void didUpdateWidget(covariant EventAssistanceCheckpointRequestSection old) {
    super.didUpdateWidget(old);
    if (!identical(widget.reviewIdentity, old.reviewIdentity)) {
      _reason.text = widget.submittedDecision?.reason ?? '';
      _choosingReporter = false;
      _reporterId = null;
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = widget.phase == EventAssistanceCheckpointPhase.ready;
    final busy = widget.phase == EventAssistanceCheckpointPhase.submitting;
    final decision = widget.submittedDecision;
    final validReason =
        _reason.text.trim().isNotEmpty && _reason.text.trim().length <= 500;
    final eligibility = widget.eligibility;
    final due = widget.request == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(widget.request!.dueAt);
    final local = MaterialLocalizations.of(context);
    final reporterOptions = widget.reporterOptions;
    final alternativeReporters = reporterOptions?.reporters
        .where(
          (reporter) =>
              reporter.operatorId != widget.request?.responsibleOperatorId,
        )
        .toList();
    final namedReporters = alternativeReporters
        ?.where(
          (reporter) =>
              reporter.displayName != null ||
              reporter.operatorId == reporterOptions?.actorUid,
        )
        .toList();
    final reasonDecided = switch (widget.phase) {
      EventAssistanceCheckpointPhase.submitting =>
        l10n.eventAssistanceCheckpointRequestSaving,
      EventAssistanceCheckpointPhase.retryRequired =>
        l10n.eventAssistanceCheckpointRequestUnconfirmed,
      EventAssistanceCheckpointPhase.refreshRequired =>
        l10n.eventAssistanceCheckpointChanged,
      EventAssistanceCheckpointPhase.saved =>
        l10n.eventAssistanceCheckpointRequestSaved,
      EventAssistanceCheckpointPhase.unavailable =>
        l10n.eventAssistanceCheckpointRequestAuthority,
      EventAssistanceCheckpointPhase.ready => '',
    };
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              widget.contextMessage,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (widget.checkpointLabel case final label?)
              CatchText(label, variant: CatchTextVariant.titleBar),
            CatchText(
              l10n.eventAssistanceCheckpointRequestBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (assistanceCheckpointRequestCopy(context, widget.request)
                case final status?)
              CatchText(
                status,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            if (due != null)
              CatchText(
                l10n.eventAssistanceCheckpointDue(
                  deadline:
                      '${local.formatMediumDate(due)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(due))}',
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            if (widget.request case final request?)
              CatchText(
                l10n.eventAssistanceCheckpointReporterCurrent(
                  name: checkpointReporterName(
                    context,
                    widget.reporterOptions,
                    request.responsibleOperatorId,
                  ),
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            if (widget.observationSummary case final summary?)
              CatchText(summary, variant: CatchTextVariant.titleRow),
          ],
        ),
        if (ready) ...[
          if (widget.members.any((m) => !m.accountedFor))
            EventAssistanceCheckpointVisitsSection(
              members: widget.members,
              names: widget.guestNames,
              reviewableGuestIds: widget.reviewableGuestIds,
              onReview: widget.onReviewGuest,
            ),
          CatchText(
            widget.request == null
                ? l10n.eventAssistanceCheckpointRequestMissing
                : eligibility == null
                ? l10n.eventAssistanceCheckpointRequestUnknown
                : switch (eligibility) {
                    AssistanceCheckpointCloseoutReady() =>
                      l10n.eventAssistanceCheckpointRequestReady,
                    AssistanceCheckpointCloseoutUnavailable(:final reason) =>
                      switch (reason) {
                        AssistanceCheckpointCloseoutUnavailableReason
                            .sourceUnavailable =>
                          l10n.eventAssistanceCheckpointSetupChanged,
                        AssistanceCheckpointCloseoutUnavailableReason
                            .reportMissing =>
                          l10n.eventAssistanceCheckpointRequestReportFirst,
                        AssistanceCheckpointCloseoutUnavailableReason
                            .reportComplete =>
                          l10n.eventAssistanceCheckpointComplete,
                        AssistanceCheckpointCloseoutUnavailableReason
                            .unresolvedMembers =>
                          l10n.eventAssistanceCheckpointRequestResolveFirst,
                        AssistanceCheckpointCloseoutUnavailableReason
                            .alreadyClosed =>
                          l10n.eventAssistanceCheckpointClosedOut,
                      },
                  },
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          if (widget.canReassign && widget.reporterOptions != null) ...[
            CatchButton(
              key: const ValueKey('checkpoint.request.changeReporter'),
              label: _choosingReporter
                  ? l10n.eventAssistanceCheckpointReporterCancel
                  : l10n.eventAssistanceCheckpointRequestReassign,
              variant: CatchButtonVariant.quiet,
              onPressed: () => setState(() {
                _choosingReporter = !_choosingReporter;
                _reporterId = null;
              }),
            ),
            if (_choosingReporter)
              CatchStack(
                gap: CatchStackGap.g8,
                children: [
                  CatchText(
                    l10n.eventAssistanceCheckpointReporterBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                  if (namedReporters?.isNotEmpty == true)
                    CatchFieldLanes.single(
                      child: CatchField<String>.select(
                        key: const ValueKey('checkpoint.request.reporter'),
                        copy: catchFieldCopy(l10n),
                        title: l10n.eventAssistanceCheckpointReporterLabel,
                        contract: CatchContractConstraints
                            .reassignEventAssistanceCheckpointReporterCallablePayloadCommandPayloadResponsibleOperatorId,
                        values: namedReporters!
                            .map((reporter) => reporter.operatorId)
                            .toList(),
                        value: _reporterId,
                        itemLabelBuilder: (id) =>
                            id == reporterOptions?.actorUid
                            ? l10n.eventAssistanceGroupYou
                            : namedReporters
                                  .firstWhere(
                                    (reporter) => reporter.operatorId == id,
                                  )
                                  .displayName!,
                        onChanged: (id) => setState(() => _reporterId = id),
                      ),
                    )
                  else
                    CatchText(
                      l10n.eventAssistanceCheckpointReporterEmpty,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  if (alternativeReporters?.length != namedReporters?.length)
                    CatchText(
                      l10n.eventAssistanceCheckpointReporterUnnamed,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                ],
              ),
          ],
          if (widget.canClose || widget.canReopen || _choosingReporter) ...[
            CatchFieldLanes.single(
              child: CatchField.input(
                key: const ValueKey('checkpoint.request.reason'),
                copy: catchFieldCopy(l10n),
                title: l10n.eventAssistanceCheckpointRequestReason,
                contract: CatchContractConstraints
                    .setEventAssistanceCheckpointCloseoutCallablePayloadCommandPayloadReason,
                controller: _reason,
                minLines: 2,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
              ),
            ),
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                if (_choosingReporter)
                  CatchButton(
                    key: const ValueKey('checkpoint.request.reassign'),
                    label: l10n.eventAssistanceCheckpointReporterSave,
                    fullWidth: true,
                    onPressed: validReason && _reporterId != null
                        ? () => widget.onConfirm(
                            ReassignCheckpointReporter(
                              reporterId: _reporterId!,
                              reason: _reason.text,
                            ),
                          )
                        : null,
                  ),
                if (!_choosingReporter && widget.canClose)
                  CatchButton(
                    key: const ValueKey('checkpoint.request.close'),
                    label: l10n.eventAssistanceCheckpointRequestClose,
                    fullWidth: true,
                    onPressed: validReason
                        ? () => widget.onConfirm(
                            CloseCheckpointRequest(_reason.text),
                          )
                        : null,
                  ),
                if (!_choosingReporter && widget.canReopen)
                  CatchButton(
                    key: const ValueKey('checkpoint.request.reopen'),
                    label: l10n.eventAssistanceCheckpointRequestReopen,
                    variant: CatchButtonVariant.secondary,
                    fullWidth: true,
                    onPressed: validReason
                        ? () => widget.onConfirm(
                            ReopenCheckpointRequest(_reason.text),
                          )
                        : null,
                  ),
              ],
            ),
          ] else if (widget.request != null)
            CatchText(
              l10n.eventAssistanceCheckpointRequestAuthority,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
        ] else ...[
          CatchNotice.inline(
            body: reasonDecided,
            tone: _checkpointPhaseTone(widget.phase),
          ),
          if ((busy ||
                  widget.phase ==
                      EventAssistanceCheckpointPhase.retryRequired) &&
              decision != null)
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchText(switch (decision) {
                  CloseCheckpointRequest() =>
                    l10n.eventAssistanceCheckpointRequestClose,
                  ReopenCheckpointRequest() =>
                    l10n.eventAssistanceCheckpointRequestReopen,
                  ReassignCheckpointReporter() =>
                    l10n.eventAssistanceCheckpointRequestReassign,
                }, variant: CatchTextVariant.titleRow),
                if (decision case ReassignCheckpointReporter(:final reporterId))
                  CatchText(
                    checkpointReporterName(
                      context,
                      widget.reporterOptions,
                      reporterId,
                    ),
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                CatchText(
                  decision.reason,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              ],
            ),
        ],
        if (widget.error != null) CatchLocalizedErrorBanner(widget.error!),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            if (widget.phase == EventAssistanceCheckpointPhase.retryRequired)
              CatchButton(
                label: l10n.eventAssistanceCheckpointRequestRetry,
                fullWidth: true,
                onPressed: widget.onRetry,
              ),
            if (ready ||
                widget.phase == EventAssistanceCheckpointPhase.refreshRequired)
              CatchButton(
                label: l10n.eventAssistanceCheckpointReload,
                variant: CatchButtonVariant.quiet,
                onPressed: widget.onReload,
              ),
            CatchButton(
              key: const ValueKey('checkpoint.request.done'),
              label: l10n.eventAssistanceVisitDone,
              variant: CatchButtonVariant.quiet,
              status: busy ? CatchButtonStatus.loading : CatchButtonStatus.idle,
              onPressed: busy ? null : widget.onDone,
            ),
          ],
        ),
      ],
    );
  }
}

String checkpointReporterName(
  BuildContext context,
  AssistanceCheckpointReporterOptions? options,
  String id,
) {
  if (id == options?.actorUid) return context.l10n.eventAssistanceGroupYou;
  for (final reporter
      in options?.reporters ?? <AssistanceCheckpointReporterCandidate>[]) {
    if (reporter.operatorId == id && reporter.displayName != null) {
      return reporter.displayName!;
    }
  }
  return context.l10n.eventAssistanceCheckpointReporterUnknown;
}

/// Saving is news, an unconfirmed or changed decision is a warning and a
/// saved one is done.
CatchNoticeTone _checkpointPhaseTone(EventAssistanceCheckpointPhase phase) =>
    switch (phase) {
      EventAssistanceCheckpointPhase.saved => CatchNoticeTone.success,
      EventAssistanceCheckpointPhase.retryRequired ||
      EventAssistanceCheckpointPhase.refreshRequired => CatchNoticeTone.warning,
      EventAssistanceCheckpointPhase.unavailable => CatchNoticeTone.neutral,
      EventAssistanceCheckpointPhase.submitting ||
      EventAssistanceCheckpointPhase.ready => CatchNoticeTone.status,
    };
