import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_limits_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_runtime_outcomes_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_automation.dart';
import 'package:catch_live/domain/event_rehearsal_runtime_configuration.dart';
import 'package:catch_live/domain/event_rehearsal_runtime_draft.dart';
import 'package:catch_live/domain/event_rehearsal_settings_change.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A compact simulation form; advanced timing and receipt scripts open on demand.
class EventRehearsalRuntimeForm extends StatefulWidget {
  const EventRehearsalRuntimeForm({
    super.key,
    required this.snapshot,
    required this.phase,
    required this.onConfigure,
    required this.onPause,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.submitted,
    this.error,
  });
  final EventRehearsalBootstrap snapshot;
  final EventAssistancePhase phase;
  final RehearsalSettingsDecision? submitted;
  final Object? error;
  final ValueChanged<RehearsalRuntimeConfiguration> onConfigure;
  final VoidCallback onPause, onRetry, onReload, onDone;
  @override
  State<EventRehearsalRuntimeForm> createState() =>
      _EventRehearsalRuntimeFormState();
}

class _EventRehearsalRuntimeFormState extends State<EventRehearsalRuntimeForm> {
  late RehearsalRuntimeDraft _draft = RehearsalRuntimeDraft.fromConfiguration(
    switch (widget.submitted) {
      RehearsalConfigureUpdates(:final configuration) => configuration,
      _ => widget.snapshot.settingsReview!.runtime?.configuration,
    },
  );
  bool _advanced = false;
  bool get _editable =>
      widget.phase == EventAssistancePhase.ready &&
      widget.snapshot.settingsReview!.canConfigure;

  void _change(RehearsalRuntimeDraft value) {
    if (_editable) setState(() => _draft = value);
  }

  Future<void> _chooseDeadline() async {
    if (!_editable) return;
    final before = _draft;
    final view = widget.snapshot.settingsReview!;
    final at = await chooseRuntimeTime(
      context,
      serverTime: view.serverTime,
      eventEnd: view.eventEnd,
      initial: _draft.responseDeadline ?? view.eventEnd,
    );
    if (!mounted || !identical(before, _draft) || at == null) {
      return;
    }
    _change(_draft.withDeadline(at));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final view = widget.snapshot.settingsReview!;
    final saved = widget.phase == EventAssistancePhase.saved;
    final runtime = view.runtime;
    final value = saved
        ? RehearsalRuntimeDraft.fromConfiguration(runtime?.configuration)
        : _draft;
    return EventAssistanceDecisionSheet(
      [
        // Once the event is over, the notice at the end says so.
        if (view.canConfigure)
          CatchSection(
            children: [
              CatchFactRow(
                label: l.eventAssistanceSettingsNow,
                value: runtime == null
                    ? l.eventAssistanceRuntimeUnconfigured
                    : runtime.status == RehearsalAutomationStatus.paused
                    ? l.eventAssistanceRuntimePaused
                    : l.eventAssistanceRuntimeConfigured,
              ),
            ],
          ),
        CatchSection(
          title: l.eventAssistanceRuntimeChannels,
          note: l.hostEventRehearsalUpdatesChannels,
          children: [
            for (final (index, route) in value.routes.indexed)
              CatchFactRow(
                label: runtimeOrderLabel(l, index),
                value: runtimeRouteLabel(l, route),
              ),
          ],
        ),
        EventAssistanceRuntimeLimitsSection(
          expiresAt: view.eventEnd,
          responseDeadline: value.responseDeadline,
          deliveryPolicy: value.deliveryPolicy,
          customizing: _advanced && _editable,
          note: value.laterChoices?.isNotEmpty ?? false
              ? l.eventAssistanceRuntimeRetainedChoices
              : null,
          onCustomize: _editable
              ? () => setState(() => _advanced = !_advanced)
              : null,
          onDeliveryChanged: (v) => _change(_draft.copy(deliveryPolicy: v)),
          onClearDeadline: () => _change(_draft.withDeadline(null)),
          onDeadline: _chooseDeadline,
        ),
        EventRehearsalRuntimeOutcomesSection(
          draft: value,
          editing: _advanced && _editable,
          consumedPrefix: RehearsalRuntimeDraft.consumedPrefix(widget.snapshot),
          onChanged: _change,
        ),
        if (_editable && !value.canConfigure(widget.snapshot))
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l.hostEventRehearsalUpdatesIssue,
          ),
      ],
      title: l.eventAssistanceRuntimeTitle,
      subtitle: l.hostEventRehearsalUpdatesBody,
      phase: widget.phase,
      readOnly: view.canConfigure ? null : l.eventAssistanceRuntimeClosed,
      save: CatchDockAction(
        key: const ValueKey('practice.save'),
        label: l.eventAssistanceRuntimeSave,
        onPressed: value.canConfigure(widget.snapshot)
            ? () => widget.onConfigure(_draft.configuration())
            : null,
      ),
      secondary:
          _editable && runtime?.status == RehearsalAutomationStatus.enabled
          ? CatchDockAction(
              key: const ValueKey('practice.pause'),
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
      saved: l.hostEventRehearsalUpdatesSaved,
    );
  }
}
