import 'package:catch_host_app/events/rehearsal_late_join_state.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_copy.dart'
    show runtimeRouteLabel;
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_commands_row.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_runtime_outcomes_section.dart'
    show rehearsalOutcomeLabel;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_late_join_rules.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_outcome.dart';
import 'package:catch_live/domain/event_rehearsal_runtime_draft.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _LateJoinField { button }

/// One made-up late joiner, in reading order: where their automatic
/// updates stand and the latest directions, then the choices (the pace
/// group they follow, where they join, places to choose later, how Catch
/// helps, the late arrival rule and channels, the response deadline and
/// the practice delivery outcomes), what they will be told, and the
/// commands: Publish directions, Save update settings, Pause or Resume.
///
/// It reads only [view] and writes nothing; every change and command is a
/// callback the late joiner sheet runs through the assistance editor.
class HostRehearsalLateJoinForm extends StatelessWidget {
  const HostRehearsalLateJoinForm({
    super.key,
    required this.view,
    required this.onGroup,
    required this.onPoint,
    required this.onLater,
    required this.onLaterLabel,
    required this.onMode,
    required this.onRules,
    required this.onChannels,
    required this.onDeadline,
    required this.onClearDeadline,
    required this.onOutcomes,
    required this.onRetry,
    required this.onReload,
    this.onPublish,
    this.onSave,
    this.onPause,
    this.onResume,
  });

  final HostRehearsalLateJoinView view;
  final ValueChanged<String> onGroup;
  final ValueChanged<String> onPoint;

  /// Adds or removes one place they can choose later.
  final ValueChanged<String> onLater;

  /// Sets the optional button label for one later place, by alternative id.
  final void Function(String pointId, String label) onLaterLabel;
  final ValueChanged<HostRehearsalLateJoinMode> onMode;

  /// Opens the group's late arrival rule.
  final VoidCallback onRules;

  /// Opens the rehearsal-wide practice channels and retries.
  final VoidCallback onChannels;
  final VoidCallback onDeadline;
  final VoidCallback onClearDeadline;
  final ValueChanged<List<RehearsalDeliveryOutcome>> onOutcomes;
  final VoidCallback onRetry;
  final VoidCallback onReload;

  /// Null when these choices cannot publish directions now.
  final VoidCallback? onPublish;

  /// Null when these choices cannot save automatic updates.
  final VoidCallback? onSave;
  final VoidCallback? onPause;
  final VoidCallback? onResume;

  /// Choices and commands are open: nothing is on its way or unresolved.
  bool get _editing =>
      view.phase == HostRehearsalLateJoinPhase.editing ||
      view.phase == HostRehearsalLateJoinPhase.applied;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final points = view.points;
    final choices = {
      for (final o in rehearsalOutcomeChoices) rehearsalOutcomeKey(o): o,
    };
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        CatchSection(
          children: [
            CatchFactRow(
              key: const ValueKey<String>('host-rehearsal-late-join-status'),
              label: l10n.eventAssistanceRuntimeTitle,
              value: [
                hostRehearsalLateJoinStatusLabel(l10n, view.status),
                if (view.remainingOutcomes case final count?)
                  l10n.hostRehearsalLateJoinOutcomesLeft(count: count),
              ].join(' · '),
            ),
            if (view.latestText case final text?)
              CatchFactRow(
                key: const ValueKey<String>('host-rehearsal-late-join-latest'),
                label: l10n.hostRehearsalLateJoinLatest,
                value: [
                  text,
                  if (view.latestReply case final reply?)
                    l10n.hostRehearsalLateJoinReplied(choice: reply),
                ].join('\n'),
              ),
          ],
        ),
        if (points == null && view.error == null)
          const EventAssistanceLoadingSection(),
        CatchSection(
          children: [
            if (view.groups.length > 1)
              CatchChoiceField<String>(
                key: const ValueKey<String>('host-rehearsal-late-join-group'),
                label: l10n.eventAssistanceMovementGroup,
                value: view.groupId,
                options: [
                  for (final group in view.groups)
                    CatchSelectionMenuItem(
                      value: group.groupId,
                      label: group.label,
                    ),
                ],
                onChanged: _picked(onGroup),
              ),
            if (points != null)
              CatchChoiceField<String>(
                key: const ValueKey<String>('host-rehearsal-late-join-point'),
                label: l10n.eventAssistanceLateJoinWhere,
                value: view.pointId,
                options: [
                  for (final point in points)
                    CatchSelectionMenuItem(
                      value: point.alternativeId,
                      label: point.label,
                    ),
                ],
                onChanged: _picked(onPoint),
              ),
            CatchChoiceField<HostRehearsalLateJoinMode>(
              key: const ValueKey<String>('host-rehearsal-late-join-mode'),
              label: l10n.eventAssistanceLateJoinMode,
              value: view.mode,
              options: [
                for (final mode in HostRehearsalLateJoinMode.values)
                  CatchSelectionMenuItem(
                    value: mode,
                    label: _modeLabel(l10n, mode),
                  ),
              ],
              onChanged: _picked(onMode),
            ),
            CatchPickerField(
              key: const ValueKey<String>('host-rehearsal-late-join-deadline'),
              label: l10n.eventAssistanceRuntimeDeadline,
              placeholder: l10n.eventAssistanceRuntimeNoDeadline,
              text: switch (view.responseDeadline) {
                null => null,
                final at => AppTimeFormatters.time(
                  DateTime.fromMillisecondsSinceEpoch(at),
                ),
              },
              error: view.deadlineRequired && view.responseDeadline == null
                  ? l10n.eventAssistanceLateJoinUnansweredBody
                  : null,
              onOpen: () => _whenEditing(onDeadline),
              onClear: () => _whenEditing(onClearDeadline),
            ),
          ],
        ),
        if (points != null && points.length > 1)
          CatchFormScope(
            limits: const {
              // No contract: the practice plan bounds the button at 80.
              _LateJoinField.button: CatchFieldLimits(maxLength: 80),
            },
            child: CatchSection(
              children: [
                CatchControlField(
                  label: l10n.hostRehearsalLateJoinLaterChoices,
                  child: CatchRail(
                    wrap: CatchRailMode.always,
                    label: l10n.hostRehearsalLateJoinLaterChoices,
                    children: [
                      for (final point in points)
                        CatchChip.choice(
                          key: ValueKey<String>(
                            'host-rehearsal-late-join-later-${point.alternativeId}',
                          ),
                          label: point.label,
                          selected: view.laterPointIds.contains(
                            point.alternativeId,
                          ),
                          mode: CatchChipMode.multiple,
                          onPressed: () =>
                              _whenEditing(() => onLater(point.alternativeId)),
                        ),
                    ],
                  ),
                ),
                for (final point in points)
                  if (view.laterPointIds.contains(point.alternativeId))
                    CatchTextField(
                      key: ValueKey<String>(
                        'host-rehearsal-late-join-label-${point.alternativeId}',
                      ),
                      // No contract: a practice plan's own button label.
                      field: _LateJoinField.button,
                      label: l10n.hostRehearsalLateJoinChoiceLabel(
                        place: point.label,
                      ),
                      example: point.label,
                      value: view.laterLabels[point.alternativeId] ?? '',
                      onChanged: (value) => _whenEditing(
                        () => onLaterLabel(point.alternativeId, value),
                      ),
                    ),
              ],
            ),
          ),
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('host-rehearsal-late-join-rules'),
              title: l10n.eventAssistanceLateJoinTitle,
              support: _rulesSummary(context, view.rules),
              onTap: () => _whenEditing(onRules),
            ),
            CatchLinkRow(
              key: const ValueKey<String>('host-rehearsal-late-join-channels'),
              title: l10n.eventAssistanceRuntimeChannels,
              support: view.routes
                  .map((r) => runtimeRouteLabel(l10n, r))
                  .join(', '),
              onTap: () => _whenEditing(onChannels),
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostEventRehearsalUpdatesScript,
          footer: EventRehearsalCommandsBody(
            body: l10n.hostEventRehearsalUpdatesScriptBody,
            commands: [
              if (view.outcomes.length < 6)
                (
                  id: 'host-rehearsal-late-join-add-outcome',
                  label: l10n.hostEventRehearsalUpdatesAddOutcome,
                  variant: CatchButtonVariant.quiet,
                  onPressed: () => _whenEditing(
                    () => onOutcomes([
                      ...view.outcomes,
                      rehearsalOutcomeChoices.first,
                    ]),
                  ),
                ),
              if (view.outcomes.length > 1)
                (
                  id: 'host-rehearsal-late-join-remove-outcome',
                  label: l10n.hostEventRehearsalUpdatesRemoveOutcome,
                  variant: CatchButtonVariant.quiet,
                  onPressed: () => _whenEditing(
                    () => onOutcomes(
                      view.outcomes.sublist(0, view.outcomes.length - 1),
                    ),
                  ),
                ),
            ],
          ),
          children: [
            for (final (index, outcome) in view.outcomes.indexed)
              CatchChoiceField<String>(
                key: ValueKey<String>(
                  'host-rehearsal-late-join-outcome-$index',
                ),
                label: l10n.hostEventRehearsalUpdatesAttempt(number: index + 1),
                value: rehearsalOutcomeKey(outcome),
                options: [
                  for (final MapEntry(:key, :value) in choices.entries)
                    CatchSelectionMenuItem(
                      value: key,
                      label: rehearsalOutcomeLabel(l10n, value),
                    ),
                ],
                onChanged: (key) => _whenEditing(
                  () => onOutcomes([...view.outcomes]..[index] = choices[key]!),
                ),
              ),
          ],
        ),
        if (view.previewKind case final kind?)
          CatchNotice.inline(
            key: const ValueKey<String>('host-rehearsal-late-join-preview'),
            title: l10n.hostRehearsalLateJoinPreview,
            tone: kind == HostRehearsalLateJoinPreviewKind.confirmed
                ? CatchNoticeTone.status
                : CatchNoticeTone.warning,
            body: switch (kind) {
              HostRehearsalLateJoinPreviewKind.awaitingDeparture =>
                l10n.hostRehearsalLateJoinAwaitingDeparture,
              HostRehearsalLateJoinPreviewKind.outsidePolicy =>
                l10n.hostRehearsalLateJoinOutsidePolicy(
                  place: view.previewText ?? '',
                ),
              HostRehearsalLateJoinPreviewKind.confirmed =>
                view.previewText ?? '',
              HostRehearsalLateJoinPreviewKind.entryClosed =>
                '${view.previewText ?? ''}\n${l10n.hostRehearsalLateJoinEntryClosed}',
            },
          ),
        if (view.error case final error?) CatchLocalizedErrorBanner(error),
        ...switch (view.phase) {
          HostRehearsalLateJoinPhase.retry => [
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              body: l10n.eventAssistanceRuntimeRetryBody,
              actions: [
                CatchNoticeAction(
                  label: l10n.eventAssistanceLateJoinRetry,
                  onPressed: onRetry,
                ),
              ],
            ),
          ],
          HostRehearsalLateJoinPhase.refresh => [
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              body: l10n.eventAssistanceLateJoinRefreshBody,
              actions: [
                CatchNoticeAction(
                  label: l10n.eventAssistanceLateJoinReload,
                  onPressed: onReload,
                ),
              ],
            ),
          ],
          HostRehearsalLateJoinPhase.applied => [
            CatchNotice.inline(
              tone: CatchNoticeTone.success,
              body: l10n.hostEventRehearsalUpdatesSaved,
            ),
          ],
          HostRehearsalLateJoinPhase.editing ||
          HostRehearsalLateJoinPhase.submitting => const <Widget>[],
        },
        EventRehearsalCommandsBody(
          body: view.mode != HostRehearsalLateJoinMode.automatic && _editing
              ? l10n.hostRehearsalLateJoinPublishNeedsAutomatic
              : null,
          busy: view.phase == HostRehearsalLateJoinPhase.submitting,
          commands: [
            (
              id: 'host-rehearsal-late-join-publish',
              label: l10n.hostRehearsalLateJoinPublish,
              variant: CatchButtonVariant.primary,
              onPressed: _command(onPublish),
            ),
            (
              id: 'host-rehearsal-late-join-save',
              label: l10n.eventAssistanceRuntimeSave,
              variant: CatchButtonVariant.secondary,
              onPressed: _command(onSave),
            ),
            if (view.status == HostRehearsalLateJoinStatus.automatic)
              (
                id: 'host-rehearsal-late-join-pause',
                label: l10n.eventAssistanceRuntimePause,
                variant: CatchButtonVariant.quiet,
                onPressed: _command(onPause),
              ),
            if (view.status == HostRehearsalLateJoinStatus.paused)
              (
                id: 'host-rehearsal-late-join-resume',
                label: l10n.hostRehearsalLateJoinResume,
                variant: CatchButtonVariant.quiet,
                onPressed: _command(onResume),
              ),
          ],
        ),
      ],
    );
  }

  /// While something is on its way the choices keep their look and wait.
  void _whenEditing(VoidCallback act) {
    if (_editing) act();
  }

  /// A command is closed while the last one has no answer or is out of date.
  VoidCallback? _command(VoidCallback? run) =>
      _editing || view.phase == HostRehearsalLateJoinPhase.submitting
      ? run
      : null;

  /// None of these choices can be taken out, so the field never hands on null.
  ValueChanged<T?> _picked<T extends Object>(ValueChanged<T> onPicked) =>
      (value) => _whenEditing(() => onPicked(value!));
}

/// The status line for one made-up guest's automatic updates.
String hostRehearsalLateJoinStatusLabel(
  AppLocalizations l10n,
  HostRehearsalLateJoinStatus status,
) => switch (status) {
  HostRehearsalLateJoinStatus.none => l10n.eventAssistanceLateJoinUnconfigured,
  HostRehearsalLateJoinStatus.automatic => l10n.hostRehearsalLateJoinAutomatic,
  HostRehearsalLateJoinStatus.paused => l10n.eventAssistanceRuntimePaused,
};

String _modeLabel(AppLocalizations l10n, HostRehearsalLateJoinMode mode) =>
    switch (mode) {
      HostRehearsalLateJoinMode.automatic =>
        l10n.eventAssistanceLateJoinAutomatic,
      HostRehearsalLateJoinMode.prepare => l10n.eventAssistanceLateJoinPrepare,
      HostRehearsalLateJoinMode.observe => l10n.eventAssistanceLateJoinObserve,
      HostRehearsalLateJoinMode.off => l10n.eventAssistanceLateJoinOff,
    };

String? _rulesSummary(BuildContext context, AssistanceLateJoinRules? rules) {
  final l10n = context.l10n;
  if (rules == null) return l10n.eventAssistanceLateJoinMissingRules;
  return [
    l10n.eventAssistanceLateJoinLimitSummary(
      count: rules.maxMessagesPerEpisode,
    ),
    switch (rules.minimumMinutesBetweenMessages) {
      0 => l10n.eventAssistanceLateJoinNoGapSummary,
      final gap => l10n.eventAssistanceLateJoinGapSummary(
        time: CatchCopyScope.of(context).duration(gap),
      ),
    },
    switch (rules.unanswered) {
      LateJoinUnansweredRule.keepUnknownUntilCutoff =>
        l10n.eventAssistanceLateJoinKeepUnknown,
      LateJoinUnansweredRule.hostReviewAtDeadline =>
        l10n.eventAssistanceLateJoinHostReview,
    },
  ].join(' · ');
}
