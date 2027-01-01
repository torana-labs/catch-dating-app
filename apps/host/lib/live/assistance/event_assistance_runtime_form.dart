import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_channels_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_limits_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_assistance_runtime_draft.dart';
import 'package:catch_live/domain/event_assistance_runtime_sender.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How and until when this event messages late guests by itself. A change that
/// got no answer stays as it was sent until it is sent again.
class EventAssistanceRuntimeForm extends StatefulWidget {
  const EventAssistanceRuntimeForm({
    super.key,
    required this.view,
    required this.choices,
    required this.phase,
    required this.sendersKnown,
    required this.onConfigure,
    required this.onPause,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.submitted,
    this.error,
  });
  final AssistanceRuntimeView view;
  final List<AssistanceRuntimeSenderChoice> choices;
  final EventAssistancePhase phase;
  final bool sendersKnown;
  final AssistanceRuntimeCommand? submitted;
  final Object? error;
  final ValueChanged<AssistanceRuntimeDraft> onConfigure;
  final VoidCallback onPause, onRetry, onReload, onDone;
  @override
  State<EventAssistanceRuntimeForm> createState() =>
      _EventAssistanceRuntimeFormState();
}

class _EventAssistanceRuntimeFormState
    extends State<EventAssistanceRuntimeForm> {
  late AssistanceRuntimeDraft _draft = switch (widget.submitted) {
    AssistanceRuntimeConfigure(:final configuration) => AssistanceRuntimeDraft(
      expiresAt: configuration.expiresAt,
      responseDeadline: configuration.responseDeadline,
      deliveryPolicy: configuration.deliveryPolicy,
      maxEvaluations: configuration.maxEvaluations,
      laterChoices: configuration.laterChoices,
    ),
    _ => AssistanceRuntimeDraft.fromView(widget.view),
  };
  bool _customizing = false;
  bool get _editable => widget.phase == EventAssistancePhase.ready;
  bool get _canConfigure =>
      _editable && widget.sendersKnown && widget.view.canConfigure;

  void _change(AssistanceRuntimeDraft draft) {
    if (_canConfigure) setState(() => _draft = draft);
  }

  Future<void> _chooseTime(bool deadline) async {
    if (!_canConfigure) return;
    final before = _draft;
    final at = await chooseRuntimeTime(
      context,
      serverTime: widget.view.serverTime,
      eventEnd: widget.view.eventEnd,
      initial: deadline
          ? _draft.responseDeadline ?? _draft.expiresAt
          : _draft.expiresAt,
    );
    if (!mounted || !identical(before, _draft) || at == null) return;
    _change(deadline ? _draft.withDeadline(at) : _draft.withExpiry(at));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final saved = widget.phase == EventAssistancePhase.saved;
    final runtime = widget.view.runtime;
    final value = saved ? AssistanceRuntimeDraft.fromView(widget.view) : _draft;
    final issue = value.issueFor(widget.view, widget.choices);
    final savedRoutes =
        runtime?.configuration?.routes ?? const <AssistanceRuntimeRoute>[];
    final routes = switch (widget.submitted) {
      _ when saved => savedRoutes,
      AssistanceRuntimeConfigure(:final configuration) => configuration.routes,
      _ => [
        for (final sender in platformRuntimeSenders(
          widget.choices,
          saved: savedRoutes,
        ))
          AssistanceRuntimeRoute(
            route: sender.route,
            senderId: sender.senderId,
          ),
      ],
    };
    return EventAssistanceDecisionSheet(
      [
        CatchSection(
          children: [
            CatchFactRow(
              label: l.eventAssistanceSettingsNow,
              value: runtimeStatusLabel(l, widget.view.status),
            ),
          ],
        ),
        EventAssistanceRuntimeChannelsSection(
          routes: routes,
          choices: widget.choices,
        ),
        EventAssistanceRuntimeLimitsSection(
          expiresAt: value.expiresAt,
          responseDeadline: value.responseDeadline,
          deliveryPolicy: value.deliveryPolicy,
          customizing: _customizing && _canConfigure,
          note: value.laterChoices?.isNotEmpty ?? false
              ? l.eventAssistanceRuntimeRetainedChoices
              : null,
          onCustomize: _canConfigure
              ? () => setState(() => _customizing = !_customizing)
              : null,
          onExpiry: () => _chooseTime(false),
          onUseEventEnd: value.expiresAt == widget.view.eventEnd
              ? null
              : () => _change(_draft.withExpiry(widget.view.eventEnd)),
          onDeadline: () => _chooseTime(true),
          onClearDeadline: () => _change(_draft.withDeadline(null)),
          onDeliveryChanged: (policy) => _change(_draft.withDelivery(policy)),
        ),
        if (issue != null && _canConfigure)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: runtimeIssueLabel(l, issue),
          ),
        if (_editable && !widget.sendersKnown && widget.error == null)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l.eventAssistanceRuntimeReloadBody,
          ),
      ],
      title: l.eventAssistanceRuntimeTitle,
      subtitle: l.eventAssistanceRuntimeBody,
      phase: widget.phase,
      reloads: !widget.sendersKnown,
      save: CatchDockAction(
        key: const ValueKey('runtime.save'),
        label: l.eventAssistanceRuntimeSave,
        onPressed: _canConfigure && issue == null
            ? () => widget.onConfigure(_draft)
            : null,
      ),
      secondary:
          _editable && runtime?.status == AssistanceRuntimeRecordStatus.enabled
          ? CatchDockAction(
              key: const ValueKey('runtime.pause'),
              label: l.eventAssistanceRuntimePause,
              onPressed: widget.onPause,
            )
          : null,
      onRetry: widget.onRetry,
      onReload: widget.onReload,
      onDone: widget.onDone,
      error: widget.error,
      retryLabel: l.eventAssistanceLateJoinRetry,
      unconfirmed: l.eventAssistanceRuntimeRetryBody,
      changed: l.eventAssistanceRuntimeReloadBody,
      saved: runtime?.status == AssistanceRuntimeRecordStatus.paused
          ? l.eventAssistanceRuntimePauseSaved
          : l.eventAssistanceRuntimeSaved,
    );
  }
}
