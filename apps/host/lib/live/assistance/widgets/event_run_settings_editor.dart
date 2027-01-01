import 'package:catch_formats/formats.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How the event moves on, as the host picks it: the way its format does, or
/// matches or stage turns.
enum EventRunStyle {
  usual(null),
  pools(EventProgressionKind.pools),
  knockout(EventProgressionKind.knockout),
  poolsThenKnockout(EventProgressionKind.poolsThenKnockout),
  turns(EventProgressionKind.turns);

  const EventRunStyle(this.kind);

  factory EventRunStyle.of(EventProgression? progression) => values.firstWhere(
    (style) => style != usual && style.kind == progression?.kind,
    orElse: () => usual,
  );

  /// Null for the way the event's format runs.
  final EventProgressionKind? kind;
}

/// Setting up matches or stage turns: values to start from, which kind, then
/// the numbers that kind uses, and whether friends sign up as one group. The
/// server refuses a setup it can't run and says why.
class EventRunSettingsEditor extends StatelessWidget {
  const EventRunSettingsEditor({
    super.key,
    required this.draft,
    required this.formatOutcome,
    required this.onChanged,
    this.enabled = true,
  });

  final EventSuccessHostDraft draft;

  /// What the event's format records when it runs the usual way.
  final EventSuccessUnitOutcome formatOutcome;
  final ValueChanged<EventSuccessHostDraft Function(EventSuccessHostDraft)>
  onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final progression = draft.progression;
    final result = draft.result;
    final kind = progression?.kind;
    final structure = draft.structureConfig;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        if (enabled)
          CatchSection(
            title: l10n.hostRunStartFrom,
            children: [
              for (final preset in EventRunPreset.all)
                CatchTaskRow.action(
                  title: preset.label,
                  support: preset.summary,
                  action: CatchRowEndAction(
                    key: ValueKey<String>('event-run-preset-${preset.id}'),
                    label: l10n.hostRunStartUse,
                    semanticLabel: l10n.hostRunStartUseLabel(
                      name: preset.label,
                    ),
                    onPressed: () => onChanged(preset.fill),
                  ),
                ),
            ],
          ),
        CatchSection(
          title: l10n.hostRunTitle,
          children: [
            for (final style in EventRunStyle.values)
              CatchChoiceRow(
                key: ValueKey<String>('event-run-style-${style.name}'),
                contractExemption:
                    'Picks which progression to save; the choice itself is not a stored field.',
                title: switch (style) {
                  EventRunStyle.usual => l10n.hostRunUsual,
                  EventRunStyle.pools => l10n.hostRunPools,
                  EventRunStyle.knockout => l10n.hostRunKnockout,
                  EventRunStyle.poolsThenKnockout => l10n.hostRunBoth,
                  EventRunStyle.turns => l10n.hostRunTurns,
                },
                support: switch (style) {
                  EventRunStyle.usual => l10n.hostRunUsualBody,
                  EventRunStyle.pools => l10n.hostRunPoolsBody,
                  EventRunStyle.knockout => l10n.hostRunKnockoutBody,
                  EventRunStyle.poolsThenKnockout => l10n.hostRunBothBody,
                  EventRunStyle.turns => l10n.hostRunTurnsBody,
                },
                selected: style == EventRunStyle.of(progression),
                onTap: enabled ? () => _style(style) : null,
              ),
          ],
        ),
        if (progression != null && kind != null && kind.hasContests)
          CatchSection(
            children: [
              if (kind.hasMatches)
                EventRunNumberField(
                  title: l10n.hostMatchesCourts,
                  value: structure.resourceCapacity?.concurrentUnits ?? 1,
                  min: 1,
                  max: 50,
                  onChanged: enabled
                      ? (courts) =>
                            onChanged((draft) => draft.withCourts(courts))
                      : null,
                ),
              if (structure.unitKind == EventSuccessUnitKind.teams)
                EventRunNumberField(
                  title: l10n.hostRunTeamSize,
                  value: structure.unitSize,
                  min: 2,
                  max: 20,
                  onChanged: enabled
                      ? (size) => onChanged(
                          (draft) => draft.copyWith(
                            structureConfig: draft.structureConfig.copyWith(
                              unitSize: size,
                            ),
                          ),
                        )
                      : null,
                ),
              if (kind.hasPools)
                EventRunNumberField(
                  title: l10n.hostRunPoolSize,
                  value: progression.poolSize,
                  min: 3,
                  max: 12,
                  onChanged: _set(
                    (run, value) => run.copyWith(poolSize: value),
                  ),
                ),
              if (kind == EventProgressionKind.poolsThenKnockout)
                EventRunNumberField(
                  title: l10n.hostRunAdvance,
                  value: progression.advancePerPool,
                  min: 1,
                  max: progression.poolSize > 8 ? 8 : progression.poolSize - 1,
                  onChanged: _set(
                    (run, value) => run.copyWith(advancePerPool: value),
                  ),
                ),
              if (kind.hasMatches)
                CatchDurationField(
                  label: l10n.hostRunMatchMinutes,
                  minutes: progression.matchMinutes,
                  steps: _matchLengths,
                  onChanged: enabled
                      ? (minutes) => _progression(
                          (run) => run.copyWith(matchMinutes: minutes),
                        )
                      : null,
                )
              else
                CatchDurationField(
                  label: l10n.hostRunTurnMinutes,
                  minutes: progression.turnMinutes,
                  steps: _turnLengths,
                  onChanged: enabled
                      ? (minutes) => _progression(
                          (run) => run.copyWith(turnMinutes: minutes),
                        )
                      : null,
                ),
              CatchDurationField(
                label: l10n.hostRunChangeover,
                minutes: progression.changeoverMinutes,
                steps: _changeovers,
                onChanged: enabled
                    ? (minutes) => _progression(
                        (run) => run.copyWith(changeoverMinutes: minutes),
                      )
                    : null,
              ),
            ],
          ),
        if (progression != null && kind != null && kind.hasContests)
          CatchSection(
            children: [
              if (kind.hasKnockout)
                CatchSettingRow(
                  title: l10n.hostRunThirdPlace,
                  contractExemption:
                      'Saved in the run settings the callable checks.',
                  value: progression.thirdPlace,
                  onChanged: enabled
                      ? (on) =>
                            _progression((run) => run.copyWith(thirdPlace: on))
                      : null,
                ),
              // Someone has to go through from a knockout.
              if (kind == EventProgressionKind.pools)
                CatchSettingRow(
                  title: l10n.hostRunAllowDraw,
                  contractExemption:
                      'Saved in the run settings the callable checks.',
                  value: result?.allowDraw ?? false,
                  onChanged: enabled
                      ? (on) =>
                            _result((result) => result.copyWith(allowDraw: on))
                      : null,
                ),
              if (kind == EventProgressionKind.turns)
                CatchSettingRow(
                  title: l10n.hostRunJudged,
                  contractExemption:
                      'Saved in the run settings the callable checks.',
                  value: result?.kind == EventResultKind.judged,
                  onChanged: enabled
                      ? (on) => _result(
                          (result) => result.copyWith(
                            kind: on
                                ? EventResultKind.judged
                                : EventResultKind.none,
                          ),
                        )
                      : null,
                ),
            ],
          ),
        if (progression != null &&
            (kind?.hasContests ?? false) &&
            result != null &&
            result.kind == EventResultKind.judged)
          CatchSection(
            children: [
              EventRunNumberField(
                title: l10n.hostRunMinimumMark,
                value: result.minimumMark,
                min: 0,
                max: result.maximumMark - 1,
                onChanged: _mark(
                  (result, mark) => result.copyWith(minimumMark: mark),
                ),
              ),
              EventRunNumberField(
                title: l10n.hostRunMaximumMark,
                value: result.maximumMark,
                min: result.minimumMark + 1,
                max: 100,
                onChanged: _mark(
                  (result, mark) => result.copyWith(maximumMark: mark),
                ),
              ),
            ],
          ),
        if (draft.canSignUpTogether)
          CatchSection(
            children: [
              CatchSettingRow(
                key: const ValueKey<String>('event-sign-up-together'),
                title: l10n.hostEventSignUpTogetherTitle,
                contractExemption:
                    'Saved in the run settings the callable checks.',
                support: l10n.hostEventSignUpTogetherBody(
                  people: draft.structureConfig.unitSize,
                ),
                value: draft.signUpTogether,
                onChanged: enabled
                    ? (on) => onChanged(
                        (draft) => draft.copyWith(signUpTogether: on),
                      )
                    : null,
              ),
            ],
          ),
      ],
    );
  }

  void _style(EventRunStyle style) => onChanged(
    (draft) => draft.withProgression(
      (draft.progression ??
              const EventProgression(kind: EventProgressionKind.continuous))
          .copyWith(
            kind:
                style.kind ??
                (draft.structureConfig.rotationIntervalMinutes == null
                    ? EventProgressionKind.continuous
                    : EventProgressionKind.rounds),
          ),
      formatOutcome: formatOutcome,
    ),
  );

  void _progression(EventProgression Function(EventProgression) change) =>
      onChanged(
        (draft) => draft.withProgression(
          change(draft.progression!),
          formatOutcome: formatOutcome,
        ),
      );

  void _result(EventResultSettings Function(EventResultSettings) change) =>
      onChanged((draft) => draft.copyWith(result: change(draft.result!)));

  ValueChanged<int>? _set(
    EventProgression Function(EventProgression, int) change,
  ) => enabled ? (value) => _progression((run) => change(run, value)) : null;

  ValueChanged<int>? _mark(
    EventResultSettings Function(EventResultSettings, int) change,
  ) => enabled ? (value) => _result((result) => change(result, value)) : null;
}

/// Every minute up to half an hour, then the lengths people use.
final _matchLengths = [
  for (var minutes = 3; minutes < 30; minutes++) minutes,
  ...const [30, 35, 40, 45, 50, 60, 75, 90, 120, 150, 180],
];
final _turnLengths = [
  for (var minutes = 1; minutes < 30; minutes++) minutes,
  ...const [30, 35, 40, 45, 50, 60],
];

/// The time to change over between two matches or turns.
final _changeovers = [for (var minutes = 0; minutes <= 30; minutes++) minutes];

/// A whole number of the event's run.
class EventRunNumberField extends StatelessWidget with CatchOutlinedField {
  const EventRunNumberField({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.help,
  });

  final String title;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int>? onChanged;
  final String? help;

  @override
  Widget build(BuildContext context) => CatchStepperField(
    title: title,
    help: help,
    value: value,
    min: min,
    max: max,
    contractExemption: 'Saved in the run settings the callable checks.',
    decreaseSemanticLabel: context.l10n.hostRunFewer(setting: title),
    increaseSemanticLabel: context.l10n.hostRunMore(setting: title),
    onChanged: onChanged,
  );
}
