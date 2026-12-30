import 'dart:math';

import 'package:catch_host_app/live/assistance/event_assistance_departure_roster_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_departure.dart';
import 'package:catch_live/domain/event_assistance_departure_draft.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

enum EventAssistanceDeparturePhase {
  ready,
  reviewingRoster,
  submitting,
  retryRequired,
  refreshRequired,
  saved,
  unavailable,
}

/// One route alternative the event lead can move a departed group to.
typedef EventAssistanceRouteOption = ({String alternativeId, String label});

/// One departure form shared by real and synthetic transports.
///
/// With [routeChoices] and [onChangeRoute], the event lead can first move a
/// departed group to another route alternative, the same way in practice
/// and live.
class EventAssistanceDepartureSection extends StatefulWidget {
  const EventAssistanceDepartureSection({
    super.key,
    required this.reviewIdentity,
    required this.destinations,
    required this.guests,
    required this.canConfirm,
    required this.actorUid,
    required this.serverTime,
    required this.checkpointUntil,
    required this.phase,
    required this.onConfirm,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.currentDestination,
    this.sourceChanged = false,
    this.contextMessage,
    this.submittedDraft,
    this.error,
    this.rosterLoading = false,
    this.rosterError,
    this.onRetryRoster,
    this.routeChoices = const [],
    this.onChangeRoute,
    this.routeChanging = false,
  });
  final Object reviewIdentity;
  final List<EventAssistanceDepartureOption> destinations;
  final List<EventAssistanceDepartureGuest> guests;
  final bool canConfirm, sourceChanged, rosterLoading;
  final String actorUid;
  final int serverTime, checkpointUntil;
  final EventAssistanceDeparturePhase phase;
  final String? currentDestination, contextMessage;
  final EventAssistanceDepartureDraft? submittedDraft;
  final Object? error, rosterError;
  final ValueChanged<EventAssistanceDepartureDraft> onConfirm;
  final VoidCallback onRetry, onReload, onDone;

  /// Reads the guests again after [rosterError]; the choices made stay.
  final VoidCallback? onRetryRoster;

  /// Alternatives other than the active route; empty when the viewer is not
  /// the event lead or the group has not departed.
  final List<EventAssistanceRouteOption> routeChoices;
  final ValueChanged<String>? onChangeRoute;

  /// A route change is being saved.
  final bool routeChanging;
  @override
  State<EventAssistanceDepartureSection> createState() =>
      _EventAssistanceDepartureSectionState();
}

class _EventAssistanceDepartureSectionState
    extends State<EventAssistanceDepartureSection> {
  AssistanceJoiningTarget? _destination;
  String? _route;
  bool _recordRoster = false, _requestCheckpoint = false;
  Set<String> _selected = {};
  int? _dueAt;
  @override
  void didUpdateWidget(covariant EventAssistanceDepartureSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.reviewIdentity, widget.reviewIdentity) &&
        widget.phase == EventAssistanceDeparturePhase.ready) {
      _destination = null;
      _route = null;
      _recordRoster = false;
      _requestCheckpoint = false;
      _selected = {};
      _dueAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready =
        widget.phase == EventAssistanceDeparturePhase.ready &&
        widget.canConfirm;
    final busy =
        widget.phase == EventAssistanceDeparturePhase.submitting ||
        widget.phase == EventAssistanceDeparturePhase.reviewingRoster;
    final target = widget.destinations
        .where((d) => d.target == _destination)
        .firstOrNull;
    final deadlineChoices = [
      for (final minutes in [5, 10, 15, 30, 45, 60, 90, 120])
        if (widget.serverTime + minutes * 60000 <= widget.checkpointUntil)
          widget.serverTime + minutes * 60000,
    ];
    final defaultDeadline = deadlineChoices.isEmpty
        ? null
        : min(widget.serverTime + 1800000, deadlineChoices.last);
    final deadline = _dueAt ?? defaultDeadline;
    final canRequest =
        _recordRoster &&
        target != null &&
        target.target is! AssistanceFixedPlace &&
        deadlineChoices.isNotEmpty;
    final selectionValid =
        !_recordRoster ||
        !widget.rosterLoading &&
            widget.rosterError == null &&
            _selected.every((id) => widget.guests.any((g) => g.id == id));
    final submitted = widget.submittedDraft;
    String time(int at) => DateFormat.jm(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(DateTime.fromMillisecondsSinceEpoch(at));
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              l10n.eventAssistanceDepartureBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (widget.contextMessage != null)
              CatchText(
                widget.contextMessage!,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchFieldLanes.single(
              child: CatchField.content(
                copy: catchFieldCopy(l10n),
                title: l10n.eventAssistanceDepartureCurrent,
                body:
                    widget.currentDestination ??
                    l10n.eventAssistanceDepartureUnrecorded,
              ),
            ),
            if (widget.sourceChanged)
              CatchNotice.inline(
                tone: CatchNoticeTone.neutral,
                body: l10n.eventAssistanceDepartureSourceChanged,
              ),
          ],
        ),
        if (widget.phase == EventAssistanceDeparturePhase.ready &&
            widget.onChangeRoute != null &&
            widget.routeChoices.isNotEmpty)
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchFieldLanes.single(
                child: CatchField<String>.select(
                  key: const ValueKey('departure.route'),
                  copy: catchFieldCopy(l10n),
                  title: l10n.eventAssistanceRouteChangeTitle,
                  helperText: l10n.eventAssistanceRouteChangeBody,
                  contractExemption:
                      'Selects one route alternative ID from the current authorized review; the backend rechecks it against the event route.',
                  values: [
                    for (final r in widget.routeChoices) r.alternativeId,
                  ],
                  value:
                      widget.routeChoices.any((r) => r.alternativeId == _route)
                      ? _route
                      : null,
                  itemLabelBuilder: (value) => widget.routeChoices
                      .firstWhere((r) => r.alternativeId == value)
                      .label,
                  onChanged: widget.routeChanging
                      ? null
                      : (value) => setState(() => _route = value),
                ),
              ),
              CatchButton(
                key: const ValueKey('departure.changeRoute'),
                label: l10n.eventAssistanceRouteChangeConfirm,
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                status: widget.routeChanging
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed:
                    widget.routeChanging ||
                        !widget.routeChoices.any(
                          (r) => r.alternativeId == _route,
                        )
                    ? null
                    : () => widget.onChangeRoute!(_route!),
              ),
            ],
          ),
        if (ready) ...[
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchFieldLanes.single(
                child: CatchField<AssistanceJoiningTarget>.select(
                  key: const ValueKey('departure.destination'),
                  copy: catchFieldCopy(l10n),
                  title: l10n.eventAssistanceDepartureDestination,
                  contractExemption:
                      'Selects a complete generated joining-target union from the current authorized review; each variant has its own target identifier.',
                  values: widget.destinations.map((d) => d.target).toList(),
                  value: target?.target,
                  itemLabelBuilder: (value) => widget.destinations
                      .firstWhere((d) => d.target == value)
                      .label,
                  onChanged: (value) => setState(() {
                    _destination = value;
                    _requestCheckpoint = false;
                    _dueAt = null;
                  }),
                ),
              ),
              if (target != null && target.detail.isNotEmpty)
                CatchText(
                  target.detail,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              if (target != null)
                CatchFieldLanes.single(
                  child: CatchField.toggle(
                    key: const ValueKey('departure.recordRoster'),
                    copy: catchFieldCopy(l10n),
                    title: l10n.eventAssistanceDepartureRecordRoster,
                    titleMaxLines: 3,
                    contractExemption:
                        'Controls presence of the optional departureRoster payload; it is not a persisted boolean.',
                    value: _recordRoster,
                    onChanged: (value) => setState(() {
                      _recordRoster = value;
                      _selected = {};
                      _requestCheckpoint = false;
                      _dueAt = null;
                    }),
                  ),
                ),
            ],
          ),
          if (target != null && _recordRoster)
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                if (widget.rosterLoading)
                  const CatchSection.loading(rows: 3)
                else if (widget.rosterError != null)
                  CatchSection.failed(
                    message: l10n.loadFailedTheRoster,
                    retryLabel: l10n.sharedActionTryAgain,
                    onRetry: widget.onRetryRoster ?? widget.onReload,
                  )
                else
                  EventAssistanceDepartureRosterSection(
                    guests: widget.guests,
                    selectedIds: _selected,
                    onChanged: (ids) => setState(() {
                      _selected = ids;
                      _requestCheckpoint = false;
                      _dueAt = null;
                    }),
                  ),
                if (_selected.isEmpty)
                  CatchText(
                    l10n.eventAssistanceDepartureNobody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                if (canRequest)
                  CatchFieldLanes.single(
                    child: CatchField.toggle(
                      key: const ValueKey('departure.requestCheckpoint'),
                      copy: catchFieldCopy(l10n),
                      title: l10n.eventAssistanceDepartureRequestCheckpoint,
                      titleMaxLines: 3,
                      body: l10n.eventAssistanceDepartureReportMyself,
                      contractExemption:
                          'Explicitly includes a checkpointRequest for the current authenticated operator; current duty is rechecked at confirmation.',
                      value: _requestCheckpoint,
                      onChanged: (value) =>
                          setState(() => _requestCheckpoint = value),
                    ),
                  ),
                if (canRequest && _requestCheckpoint && deadline != null)
                  CatchFieldLanes.single(
                    child: CatchField<int>.select(
                      key: const ValueKey('departure.deadline'),
                      copy: catchFieldCopy(l10n),
                      title: l10n.eventAssistanceDepartureDeadline,
                      contract: CatchContractConstraints
                          .confirmEventAssistanceDepartureCallablePayloadCommandPayloadCheckpointRequestDueAt,
                      values: deadlineChoices,
                      value: deadline,
                      itemLabelBuilder: time,
                      onChanged: (value) => setState(() => _dueAt = value),
                    ),
                  ),
              ],
            ),
          CatchButton(
            label: l10n.eventAssistanceDepartureConfirm,
            fullWidth: true,
            onPressed: target == null || !selectionValid
                ? null
                : () => widget.onConfirm(
                    EventAssistanceDepartureDraft(
                      destination: target.target,
                      roster: _recordRoster
                          ? EventAssistanceDepartureRosterSelection(_selected)
                          : null,
                      checkpoint:
                          canRequest && _requestCheckpoint && deadline != null
                          ? AssistanceDepartureCheckpointRequest(
                              responsibleOperatorId: widget.actorUid,
                              dueAt: deadline,
                            )
                          : null,
                    ),
                  ),
          ),
        ] else
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchNotice.inline(
                tone: switch (widget.phase) {
                  EventAssistanceDeparturePhase.saved =>
                    CatchNoticeTone.success,
                  EventAssistanceDeparturePhase.retryRequired ||
                  EventAssistanceDeparturePhase.refreshRequired =>
                    CatchNoticeTone.warning,
                  EventAssistanceDeparturePhase.ready ||
                  EventAssistanceDeparturePhase.unavailable =>
                    CatchNoticeTone.neutral,
                  EventAssistanceDeparturePhase.reviewingRoster ||
                  EventAssistanceDeparturePhase.submitting =>
                    CatchNoticeTone.status,
                },
                body: switch (widget.phase) {
                  EventAssistanceDeparturePhase.ready ||
                  EventAssistanceDeparturePhase.unavailable =>
                    l10n.eventAssistanceDepartureUnavailable,
                  EventAssistanceDeparturePhase.reviewingRoster =>
                    l10n.eventAssistanceDepartureReviewing,
                  EventAssistanceDeparturePhase.submitting =>
                    l10n.eventAssistanceDepartureSaving,
                  EventAssistanceDeparturePhase.retryRequired =>
                    l10n.eventAssistanceDepartureUnknown,
                  EventAssistanceDeparturePhase.refreshRequired =>
                    l10n.eventAssistanceDepartureChanged,
                  EventAssistanceDeparturePhase.saved =>
                    l10n.eventAssistanceDepartureSaved,
                },
              ),
              if (submitted != null &&
                  widget.phase != EventAssistanceDeparturePhase.saved) ...[
                CatchText(
                  widget.destinations
                          .where((d) => d.target == submitted.destination)
                          .firstOrNull
                          ?.label ??
                      l10n.eventAssistanceDepartureDestination,
                  variant: CatchTextVariant.titleRow,
                ),
                CatchText(
                  submitted.roster == null
                      ? l10n.eventAssistanceDepartureRosterSkipped
                      : l10n.eventAssistanceDepartureSelected(
                          count: submitted.roster!.attendeeIds.length,
                        ),
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                if (submitted.checkpoint != null)
                  CatchText(
                    l10n.eventAssistanceDepartureReportAt(
                      time: time(submitted.checkpoint!.dueAt),
                    ),
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
              ],
            ],
          ),
        if (widget.error != null) CatchLocalizedErrorBanner(widget.error!),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            if (widget.phase == EventAssistanceDeparturePhase.retryRequired)
              CatchButton(
                label: l10n.eventAssistanceDepartureRetry,
                fullWidth: true,
                onPressed: widget.onRetry,
              ),
            if (widget.phase == EventAssistanceDeparturePhase.refreshRequired ||
                widget.phase == EventAssistanceDeparturePhase.unavailable ||
                widget.phase == EventAssistanceDeparturePhase.ready &&
                    !widget.canConfirm)
              CatchButton(
                label: l10n.eventAssistanceDepartureReload,
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                onPressed: widget.onReload,
              ),
            CatchButton(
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
