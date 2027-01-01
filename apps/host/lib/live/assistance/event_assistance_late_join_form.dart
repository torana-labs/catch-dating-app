import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_destination_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_rules_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_late_join_draft.dart';
import 'package:catch_live/domain/event_assistance_late_join_rules.dart';
import 'package:catch_live/domain/event_assistance_late_join_setting.dart';
import 'package:catch_live/domain/event_assistance_late_join_setup.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// How late guests are helped, for the event or for one group. The live and the
/// practice sheet share it; each says who may change it.
class EventAssistanceLateJoinForm extends StatefulWidget {
  const EventAssistanceLateJoinForm({
    super.key,
    required this.initialDraft,
    required this.groupId,
    required this.groupLabel,
    required this.setup,
    required this.serverTime,
    required this.status,
    required this.origin,
    required this.phase,
    required this.onSave,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.runtimeTiming = LateJoinRuntimeTiming.notReviewed,
    this.suggestedRules,
    this.submittedDraft,
    this.error,
    this.readOnly,
  });
  final LateJoinSettingDraft initialDraft;
  final String groupId, groupLabel;
  final LateJoinSettingSetup? setup;
  final int serverTime;
  final LateJoinRuntimeTiming runtimeTiming;
  final AssistanceSettingStatus status;
  final AssistanceSettingOrigin origin;
  final EventAssistancePhase phase;
  final AssistanceLateJoinRules? suggestedRules;
  final LateJoinSettingDraft? submittedDraft;
  final Object? error;

  /// Why nobody can change these rules now.
  final String? readOnly;
  final ValueChanged<LateJoinSettingDraft> onSave;
  final VoidCallback onRetry, onReload, onDone;
  @override
  State<EventAssistanceLateJoinForm> createState() =>
      _EventAssistanceLateJoinFormState();
}

class _EventAssistanceLateJoinFormState
    extends State<EventAssistanceLateJoinForm> {
  late LateJoinSettingDraft _draft =
      widget.submittedDraft ?? widget.initialDraft;
  bool _customizing = false;
  bool get _editable =>
      widget.phase == EventAssistancePhase.ready && widget.readOnly == null;

  void _change(LateJoinSettingDraft value) {
    if (_editable) setState(() => _draft = value);
  }

  Future<void> _chooseCutoff() async {
    final setup = widget.setup;
    final rules = _draft.rules;
    if (!_editable ||
        setup == null ||
        rules == null ||
        setup.eventEnd <= widget.serverTime) {
      return;
    }
    final first = DateTime.fromMillisecondsSinceEpoch(widget.serverTime);
    final last = DateTime.fromMillisecondsSinceEpoch(setup.eventEnd);
    final raw = rules.cutoff is LateJoinAtTime
        ? (rules.cutoff as LateJoinAtTime).at
        : setup.eventEnd;
    var chosen = DateTime.fromMillisecondsSinceEpoch(
      raw.clamp(widget.serverTime, setup.eventEnd).toInt(),
    );
    if (!DateUtils.isSameDay(first, last)) {
      final day = await showCatchDatePicker(
        context: context,
        initialDate: chosen,
        firstDate: first,
        lastDate: last,
        copy: catchDatePickerCopy(context.l10n),
      );
      if (!mounted || !_editable || day == null) {
        return;
      }
      chosen = DateTime(
        day.year,
        day.month,
        day.day,
        chosen.hour,
        chosen.minute,
      );
    }
    final time = await showCatchTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(chosen),
      copy: catchTimePickerCopy(context.l10n),
    );
    if (!mounted || !_editable || time == null) {
      return;
    }
    final at = DateTime(
      chosen.year,
      chosen.month,
      chosen.day,
      time.hour,
      time.minute,
    ).millisecondsSinceEpoch;
    _change(_draft.withRules(rules.copyWith(cutoff: LateJoinAtTime(at))));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final saved = widget.phase == EventAssistancePhase.saved;
    final value = saved ? widget.initialDraft : _draft;
    final rules = value.rules;
    final setup = widget.setup;
    final issue = value.issueForSetup(
      groupId: widget.groupId,
      serverTime: widget.serverTime,
      setup: setup,
      runtimeTiming: widget.runtimeTiming,
    );
    final suggested = widget.suggestedRules;
    final changing = _customizing && _editable && setup != null;
    return EventAssistanceDecisionSheet(
      [
        CatchSection(
          footer: switch (lateJoinOriginLabel(
            l10n,
            widget.origin,
            widget.groupId,
          )) {
            null => null,
            final origin => CatchText(
              origin,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          },
          children: [
            CatchFactRow(
              label: widget.groupLabel,
              value: lateJoinStatusLabel(l10n, widget.status),
            ),
          ],
        ),
        if (widget.readOnly == null && !saved)
          CatchSection(
            children: [
              CatchChoiceField<LateJoinDraftMode>(
                key: const ValueKey('lateJoin.mode'),
                label: l10n.eventAssistanceLateJoinMode,
                help: lateJoinModeBody(l10n, value.mode),
                value: value.mode,
                options: [
                  for (final mode in LateJoinDraftMode.values)
                    if (mode != LateJoinDraftMode.inherit ||
                        widget.groupId != 'event:whole')
                      CatchSelectionMenuItem(
                        value: mode,
                        label: lateJoinModeLabel(l10n, mode),
                      ),
                ],
                onChanged: (mode) => _change(_draft.withMode(mode!)),
              ),
            ],
          )
        else
          CatchSection(
            children: [
              CatchFactRow(
                label: l10n.eventAssistanceLateJoinMode,
                value: lateJoinModeLabel(l10n, value.mode),
              ),
            ],
          ),
        if (rules != null && value.mode != LateJoinDraftMode.inherit) ...[
          if (!changing)
            CatchSection(
              title: l10n.hostFormatsRules,
              action: _editable && setup != null
                  ? CatchSectionAction(
                      label: l10n.eventAssistanceSettingsChange,
                      onPressed: () => setState(() => _customizing = true),
                    )
                  : null,
              children: [
                CatchFactRow(
                  label: l10n.eventAssistanceLateJoinWhere,
                  value: lateJoinDestinationLabel(
                    l10n,
                    rules.destination,
                    setup,
                  ),
                ),
                CatchFactRow(
                  label: l10n.eventAssistanceLateJoinWindow,
                  value: switch (rules.cutoff) {
                    LateJoinEventEnd() => l10n.eventAssistanceLateJoinEventEnd,
                    LateJoinAtTime(:final at) =>
                      l10n.eventAssistanceLateJoinCutoffSummary(
                        time: lateJoinTimeLabel(at),
                      ),
                  },
                ),
                CatchFactRow(
                  label: l10n.eventAssistanceLateJoinMaximum,
                  value: '${rules.maxMessagesPerEpisode}',
                ),
                CatchFactRow(
                  label: l10n.eventAssistanceLateJoinGap,
                  value: CatchCopyScope.of(
                    context,
                  ).duration(rules.minimumMinutesBetweenMessages),
                ),
              ],
            )
          else ...[
            EventAssistanceLateJoinDestinationSection(
              value: rules.destination,
              setup: setup,
              onHide: () => setState(() => _customizing = false),
              onChanged: (destination) => _change(
                _draft.withRules(rules.copyWith(destination: destination)),
              ),
            ),
            EventAssistanceLateJoinRulesSection(
              rules: rules,
              setup: setup,
              serverTime: widget.serverTime,
              onChanged: (rules) => _change(_draft.withRules(rules)),
              onChooseCutoff: _chooseCutoff,
            ),
          ],
        ],
        if (issue != null && _editable)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: lateJoinIssueLabel(l10n, issue),
          ),
        CatchText(
          l10n.eventAssistanceLateJoinDeliveryRequired,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
      title: l10n.eventAssistanceLateJoinTitle,
      subtitle: l10n.eventAssistanceLateJoinBody,
      phase: widget.phase,
      readOnly: widget.readOnly,
      save: CatchDockAction(
        key: const ValueKey('lateJoin.save'),
        label: l10n.eventAssistanceLateJoinSave,
        onPressed: issue == null ? () => widget.onSave(_draft) : null,
      ),
      secondary: changing && suggested != null
          ? CatchDockAction(
              label: l10n.eventAssistanceLateJoinRestore,
              onPressed: () => _change(_draft.withRules(suggested)),
            )
          : null,
      onRetry: widget.onRetry,
      onReload: widget.onReload,
      onDone: widget.onDone,
      error: widget.error,
      retryLabel: l10n.eventAssistanceLateJoinRetry,
      unconfirmed: l10n.eventAssistanceLateJoinRetryBody,
      changed: l10n.eventAssistanceLateJoinRefreshBody,
      saved: l10n.eventAssistanceLateJoinSavedBody,
    );
  }
}
