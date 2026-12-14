import 'package:catch_dating_app/contexts/live/domain/event_assistance_checkpoint.dart';
import 'package:catch_dating_app/contexts/live/domain/event_assistance_checkpoint_request.dart';
import 'package:catch_dating_app/event_success/presentation/event_assistance_checkpoint_section.dart';
import 'package:catch_dating_app/event_success/presentation/event_assistance_checkpoint_visits_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CatchLegacyText(
          widget.contextMessage,
          variant: CatchLegacyTextVariant.supporting,
        ),
        if (widget.checkpointLabel case final label?) ...[
          gapH8,
          CatchLegacyText(label, variant: CatchLegacyTextVariant.titleL),
        ],
        gapH12,
        CatchLegacyText(
          l10n.eventAssistanceCheckpointRequestBody,
          variant: CatchLegacyTextVariant.supporting,
        ),
        if (assistanceCheckpointRequestCopy(context, widget.request)
            case final status?) ...[
          gapH12,
          CatchLegacyText(status, variant: CatchLegacyTextVariant.supporting),
        ],
        if (due != null) ...[
          gapH8,
          CatchLegacyText(
            l10n.eventAssistanceCheckpointDue(
              deadline:
                  '${local.formatMediumDate(due)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(due))}',
            ),
            variant: CatchLegacyTextVariant.supporting,
          ),
        ],
        if (widget.request case final request?) ...[
          gapH8,
          CatchLegacyText(
            l10n.eventAssistanceCheckpointReporterCurrent(
              name: checkpointReporterName(
                context,
                widget.reporterOptions,
                request.responsibleOperatorId,
              ),
            ),
            variant: CatchLegacyTextVariant.supporting,
          ),
        ],
        if (widget.observationSummary case final summary?) ...[
          gapH8,
          CatchLegacyText(
            summary,
            variant: CatchLegacyTextVariant.titleS,
            color: CatchTokens.of(context).ink,
          ),
        ],
        if (ready) ...[
          if (widget.members.any((m) => !m.accountedFor)) ...[
            gapH12,
            EventAssistanceCheckpointVisitsSection(
              members: widget.members,
              names: widget.guestNames,
              reviewableGuestIds: widget.reviewableGuestIds,
              onReview: widget.onReviewGuest,
            ),
          ],
          gapH12,
          CatchLegacyText(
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
            variant: CatchLegacyTextVariant.supporting,
          ),
          if (widget.canReassign && widget.reporterOptions != null) ...[
            gapH8,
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
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CatchLegacyText(
                    l10n.eventAssistanceCheckpointReporterBody,
                    variant: CatchLegacyTextVariant.supporting,
                  ),
                  gapH8,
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
                    CatchLegacyText(
                      l10n.eventAssistanceCheckpointReporterEmpty,
                      variant: CatchLegacyTextVariant.supporting,
                    ),
                  if (alternativeReporters?.length != namedReporters?.length)
                    CatchLegacyText(
                      l10n.eventAssistanceCheckpointReporterUnnamed,
                      variant: CatchLegacyTextVariant.supporting,
                    ),
                ],
              ),
          ],
          if (widget.canClose || widget.canReopen || _choosingReporter) ...[
            gapH12,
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
            gapH12,
            if (_choosingReporter)
              CatchButton(
                key: const ValueKey('checkpoint.request.reassign'),
                label: l10n.eventAssistanceCheckpointReporterSave,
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
                onPressed: validReason
                    ? () =>
                          widget.onConfirm(CloseCheckpointRequest(_reason.text))
                    : null,
              ),
            if (!_choosingReporter && widget.canReopen) ...[
              gapH8,
              CatchButton(
                key: const ValueKey('checkpoint.request.reopen'),
                label: l10n.eventAssistanceCheckpointRequestReopen,
                variant: CatchButtonVariant.secondary,
                onPressed: validReason
                    ? () => widget.onConfirm(
                        ReopenCheckpointRequest(_reason.text),
                      )
                    : null,
              ),
            ],
          ] else if (widget.request != null) ...[
            gapH8,
            CatchLegacyText(
              l10n.eventAssistanceCheckpointRequestAuthority,
              variant: CatchLegacyTextVariant.supporting,
            ),
          ],
        ] else ...[
          gapH12,
          CatchLegacyText(switch (widget.phase) {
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
          }, variant: CatchLegacyTextVariant.supporting),
          if ((busy ||
                  widget.phase ==
                      EventAssistanceCheckpointPhase.retryRequired) &&
              decision != null) ...[
            gapH8,
            CatchLegacyText(
              switch (decision) {
                CloseCheckpointRequest() =>
                  l10n.eventAssistanceCheckpointRequestClose,
                ReopenCheckpointRequest() =>
                  l10n.eventAssistanceCheckpointRequestReopen,
                ReassignCheckpointReporter() =>
                  l10n.eventAssistanceCheckpointRequestReassign,
              },
              variant: CatchLegacyTextVariant.titleS,
              color: CatchTokens.of(context).ink,
            ),
            gapH8,
            if (decision case ReassignCheckpointReporter(
              :final reporterId,
            )) ...[
              CatchLegacyText(
                checkpointReporterName(
                  context,
                  widget.reporterOptions,
                  reporterId,
                ),
                variant: CatchLegacyTextVariant.supporting,
              ),
              gapH8,
            ],
            CatchLegacyText(
              decision.reason,
              variant: CatchLegacyTextVariant.supporting,
            ),
          ],
        ],
        if (widget.error != null) ...[
          gapH12,
          CatchLocalizedErrorBanner(widget.error!),
        ],
        if (widget.phase == EventAssistanceCheckpointPhase.retryRequired) ...[
          gapH12,
          CatchButton(
            label: l10n.eventAssistanceCheckpointRequestRetry,
            onPressed: widget.onRetry,
          ),
        ],
        if (ready ||
            widget.phase == EventAssistanceCheckpointPhase.refreshRequired) ...[
          gapH8,
          CatchButton(
            label: l10n.eventAssistanceCheckpointReload,
            variant: CatchButtonVariant.quiet,
            onPressed: widget.onReload,
          ),
        ],
        gapH8,
        CatchButton(
          key: const ValueKey('checkpoint.request.done'),
          label: l10n.eventAssistanceVisitDone,
          variant: CatchButtonVariant.quiet,
          status: busy ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          onPressed: busy ? null : widget.onDone,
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
