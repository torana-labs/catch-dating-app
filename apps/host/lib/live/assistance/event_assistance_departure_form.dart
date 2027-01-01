import 'dart:math';

import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_departure.dart';
import 'package:catch_live/domain/event_assistance_departure_draft.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One route alternative the event lead can move a departed group to.
typedef EventAssistanceRouteOption = ({String alternativeId, String label});

/// A group has left: where to, who went along and who checks that they arrive.
/// The live and the practice sheet share it.
///
/// With [routeChoices] and [onChangeRoute], the event lead can first move a
/// group that has left to another route.
class EventAssistanceDepartureForm extends StatefulWidget {
  const EventAssistanceDepartureForm({
    super.key,
    required this.groupLabel,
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
    this.routeChoices = const [],
    this.onChangeRoute,
    this.routeChanging = false,
    this.routeError,
  });
  final String groupLabel;
  final List<EventAssistanceDepartureOption> destinations;
  final List<EventAssistanceDepartureGuest> guests;
  final bool canConfirm, sourceChanged, rosterLoading;
  final String actorUid;
  final int serverTime, checkpointUntil;
  final EventAssistancePhase phase;
  final String? currentDestination, contextMessage;
  final EventAssistanceDepartureDraft? submittedDraft;
  final Object? error, rosterError;
  final ValueChanged<EventAssistanceDepartureDraft> onConfirm;
  final VoidCallback onRetry, onReload, onDone;

  /// Alternatives other than the active route; empty when the viewer is not
  /// the event lead or the group has not departed.
  final List<EventAssistanceRouteOption> routeChoices;
  final ValueChanged<String>? onChangeRoute;

  /// A route change is being saved.
  final bool routeChanging;
  final Object? routeError;
  @override
  State<EventAssistanceDepartureForm> createState() =>
      _EventAssistanceDepartureFormState();
}

class _EventAssistanceDepartureFormState
    extends State<EventAssistanceDepartureForm> {
  late AssistanceJoiningTarget? _destination =
      widget.submittedDraft?.destination;
  String? _route;
  late bool _recordRoster = widget.submittedDraft?.roster != null;
  late bool _requestCheckpoint = widget.submittedDraft?.checkpoint != null;
  late Set<String> _selected =
      widget.submittedDraft?.roster?.attendeeIds.toSet() ?? {};
  late int? _dueAt = widget.submittedDraft?.checkpoint?.dueAt;

  void _change(VoidCallback change) {
    if (widget.phase == EventAssistancePhase.ready) setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final saved = widget.phase == EventAssistancePhase.saved;
    final target = widget.destinations
        .where((d) => d.target == _destination)
        .firstOrNull;
    final deadlines = <int>{
      for (final minutes in [5, 10, 15, 30, 45, 60, 90, 120])
        if (widget.serverTime + minutes * 60000 <= widget.checkpointUntil)
          widget.serverTime + minutes * 60000,
      ?_dueAt,
    }.toList()..sort();
    final deadline =
        _dueAt ??
        (deadlines.isEmpty
            ? null
            : min(widget.serverTime + 1800000, deadlines.last));
    final canRequest =
        _recordRoster &&
        target != null &&
        target.target is! AssistanceFixedPlace &&
        deadline != null;
    final selectionValid =
        !_recordRoster ||
        !widget.rosterLoading &&
            widget.rosterError == null &&
            _selected.every((id) => widget.guests.any((g) => g.id == id));
    final route = widget.routeChoices
        .where((r) => r.alternativeId == _route)
        .firstOrNull;
    return EventAssistanceDecisionSheet(
      [
        if (widget.contextMessage case final message?)
          CatchText(
            message,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        CatchSection(
          footer: widget.sourceChanged
              ? CatchText(
                  l10n.eventAssistanceDepartureSourceChanged,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                )
              : null,
          children: [
            CatchFactRow(
              label: l10n.eventAssistanceDepartureCurrent,
              value:
                  widget.currentDestination ??
                  l10n.eventAssistanceDepartureUnrecorded,
            ),
          ],
        ),
        if (widget.phase == EventAssistancePhase.ready &&
            widget.onChangeRoute != null &&
            widget.routeChoices.isNotEmpty) ...[
          CatchSection(
            children: [
              CatchChoiceField<String>(
                key: const ValueKey('departure.route'),
                label: l10n.eventAssistanceRouteChangeTitle,
                help: l10n.eventAssistanceRouteChangeBody,
                value: route?.alternativeId,
                options: [
                  for (final option in widget.routeChoices)
                    CatchSelectionMenuItem(
                      value: option.alternativeId,
                      label: option.label,
                    ),
                ],
                onChanged: (id) {
                  if (!widget.routeChanging) setState(() => _route = id);
                },
              ),
              CatchButton(
                key: const ValueKey('departure.changeRoute'),
                label: l10n.eventAssistanceRouteChangeConfirm,
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                status: widget.routeChanging
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: route == null
                    ? null
                    : () => widget.onChangeRoute!(route.alternativeId),
              ),
            ],
          ),
          if (widget.routeError case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        ],
        if (widget.canConfirm && !saved) ...[
          CatchSection(
            children: [
              CatchChoiceField<AssistanceJoiningTarget>(
                key: const ValueKey('departure.destination'),
                label: l10n.eventAssistanceDepartureDestination,
                help: target == null || target.detail.isEmpty
                    ? null
                    : target.detail,
                value: target?.target,
                options: [
                  for (final option in widget.destinations)
                    CatchSelectionMenuItem(
                      value: option.target,
                      label: option.label,
                    ),
                ],
                onChanged: (value) => _change(() {
                  _destination = value;
                  _requestCheckpoint = false;
                  _dueAt = null;
                }),
              ),
            ],
          ),
          if (target != null)
            CatchSection(
              children: [
                CatchSettingRow(
                  key: const ValueKey('departure.recordRoster'),
                  title: l10n.eventAssistanceDepartureRecordRoster,
                  contractExemption:
                      'Says whether the departure carries a list of who left; '
                      'it is not stored itself.',
                  value: _recordRoster,
                  onChanged: (value) => _change(() {
                    _recordRoster = value;
                    _selected = {};
                    _requestCheckpoint = false;
                    _dueAt = null;
                  }),
                ),
                if (canRequest)
                  CatchSettingRow(
                    key: const ValueKey('departure.requestCheckpoint'),
                    title: l10n.eventAssistanceDepartureRequestCheckpoint,
                    support: l10n.eventAssistanceDepartureReportMyself,
                    contractExemption:
                        'Asks the signed-in host to check arrivals; their job '
                        'is checked again when this is saved.',
                    value: _requestCheckpoint,
                    onChanged: (value) =>
                        _change(() => _requestCheckpoint = value),
                  ),
              ],
            ),
          if (canRequest && _requestCheckpoint)
            CatchSection(
              children: [
                CatchChoiceField<int>(
                  key: const ValueKey('departure.deadline'),
                  label: l10n.eventAssistanceDepartureDeadline,
                  value: deadline,
                  options: [
                    for (final at in deadlines)
                      CatchSelectionMenuItem(
                        value: at,
                        label: AppTimeFormatters.time(
                          DateTime.fromMillisecondsSinceEpoch(at),
                        ),
                      ),
                  ],
                  onChanged: (at) => _change(() => _dueAt = at),
                ),
              ],
            ),
          if (target != null && _recordRoster)
            if (widget.rosterLoading)
              const EventAssistanceLoadingSection()
            else if (widget.rosterError case final error?)
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.event,
                onRetry: widget.onReload,
              )
            else
              EventAssistanceDepartureRosterSection(
                guests: widget.guests,
                selectedIds: _selected,
                onChanged: (ids) => _change(() => _selected = ids),
              ),
        ],
      ],
      title: l10n.eventAssistanceDepartureTitle,
      subtitle: l10n.eventAssistanceDepartureBody,
      fact: widget.groupLabel,
      phase: widget.phase,
      readOnly: widget.canConfirm
          ? null
          : l10n.eventAssistanceDepartureUnavailable,
      save: CatchDockAction(
        key: const ValueKey('departure.confirm'),
        label: l10n.eventAssistanceDepartureConfirm,
        onPressed: target == null || !selectionValid
            ? null
            : () {
                if (widget.routeChanging) return;
                widget.onConfirm(
                  EventAssistanceDepartureDraft(
                    destination: target.target,
                    roster: _recordRoster
                        ? EventAssistanceDepartureRosterSelection(_selected)
                        : null,
                    checkpoint: canRequest && _requestCheckpoint
                        ? AssistanceDepartureCheckpointRequest(
                            responsibleOperatorId: widget.actorUid,
                            dueAt: deadline,
                          )
                        : null,
                  ),
                );
              },
      ),
      onRetry: widget.onRetry,
      onReload: widget.onReload,
      onDone: widget.onDone,
      error: widget.error,
      retryLabel: l10n.eventAssistanceDepartureRetry,
      unconfirmed: l10n.eventAssistanceDepartureUnknown,
      changed: l10n.eventAssistanceDepartureChanged,
      saved: l10n.eventAssistanceDepartureSaved,
    );
  }
}
