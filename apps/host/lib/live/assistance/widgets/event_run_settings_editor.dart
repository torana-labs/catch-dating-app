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
      gap: CatchStackGap.g20,
      children: [
        CatchSection(
          children: [
            CatchChoiceField<EventRunStyle>(
              key: const ValueKey<String>('event-run-style'),
              label: l10n.hostRunTitle,
              value: EventRunStyle.of(progression),
              options: [
                for (final style in EventRunStyle.values)
                  CatchSelectionMenuItem(
                    value: style,
                    label: switch (style) {
                      EventRunStyle.usual => l10n.hostRunUsual,
                      EventRunStyle.pools => l10n.hostRunPools,
                      EventRunStyle.knockout => l10n.hostRunKnockout,
                      EventRunStyle.poolsThenKnockout => l10n.hostRunBoth,
                      EventRunStyle.turns => l10n.hostRunTurns,
                    },
                    sublabel: switch (style) {
                      EventRunStyle.usual => l10n.hostRunUsualBody,
                      EventRunStyle.pools => l10n.hostRunPoolsBody,
                      EventRunStyle.knockout => l10n.hostRunKnockoutBody,
                      EventRunStyle.poolsThenKnockout => l10n.hostRunBothBody,
                      EventRunStyle.turns => l10n.hostRunTurnsBody,
                    },
                  ),
              ],
              onChanged: enabled
                  ? (style) {
                      if (style != null) _style(style);
                    }
                  : null,
            ),
          ],
        ),
        if (progression != null && kind != null && kind.hasContests)
          CatchSection(
            children: [
              if (kind.hasMatches)
                EventRunNumberRow(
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
                EventRunNumberRow(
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
                EventRunNumberRow(
                  title: l10n.hostRunPoolSize,
                  value: progression.poolSize,
                  min: 3,
                  max: 12,
                  onChanged: _set(
                    (run, value) => run.copyWith(poolSize: value),
                  ),
                ),
              if (kind == EventProgressionKind.poolsThenKnockout)
                EventRunNumberRow(
                  title: l10n.hostRunAdvance,
                  value: progression.advancePerPool,
                  min: 1,
                  max: progression.poolSize > 8 ? 8 : progression.poolSize - 1,
                  onChanged: _set(
                    (run, value) => run.copyWith(advancePerPool: value),
                  ),
                ),
              if (kind.hasMatches)
                EventRunNumberRow(
                  title: l10n.hostRunMatchMinutes,
                  value: progression.matchMinutes,
                  min: 3,
                  max: 180,
                  onChanged: _set(
                    (run, value) => run.copyWith(matchMinutes: value),
                  ),
                )
              else
                EventRunNumberRow(
                  title: l10n.hostRunTurnMinutes,
                  value: progression.turnMinutes,
                  min: 1,
                  max: 60,
                  onChanged: _set(
                    (run, value) => run.copyWith(turnMinutes: value),
                  ),
                ),
              EventRunNumberRow(
                title: l10n.hostRunChangeover,
                value: progression.changeoverMinutes,
                min: 0,
                max: 30,
                onChanged: _set(
                  (run, value) => run.copyWith(changeoverMinutes: value),
                ),
              ),
              if (kind.hasKnockout)
                EventRunSwitchRow(
                  title: l10n.hostRunThirdPlace,
                  value: progression.thirdPlace,
                  onChanged: enabled
                      ? (on) =>
                            _progression((run) => run.copyWith(thirdPlace: on))
                      : null,
                ),
              // Someone has to go through from a knockout.
              if (kind == EventProgressionKind.pools)
                EventRunSwitchRow(
                  title: l10n.hostRunAllowDraw,
                  value: result?.allowDraw ?? false,
                  onChanged: enabled
                      ? (on) =>
                            _result((result) => result.copyWith(allowDraw: on))
                      : null,
                ),
              if (kind == EventProgressionKind.turns)
                EventRunSwitchRow(
                  title: l10n.hostRunJudged,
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
              if (result != null && result.kind == EventResultKind.judged) ...[
                EventRunNumberRow(
                  title: l10n.hostRunMinimumMark,
                  value: result.minimumMark,
                  min: 0,
                  max: result.maximumMark - 1,
                  onChanged: _mark(
                    (result, mark) => result.copyWith(minimumMark: mark),
                  ),
                ),
                EventRunNumberRow(
                  title: l10n.hostRunMaximumMark,
                  value: result.maximumMark,
                  min: result.minimumMark + 1,
                  max: 100,
                  onChanged: _mark(
                    (result, mark) => result.copyWith(maximumMark: mark),
                  ),
                ),
              ],
            ],
          ),
        if (enabled)
          CatchSection(
            title: l10n.hostRunStartFrom,
            children: [
              for (final preset in EventRunPreset.all)
                CatchIndexRow(
                  title: preset.label,
                  subtitle: preset.summary,
                  onTap: null,
                  end: CatchRowEnd.action(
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
        if (draft.canSignUpTogether)
          CatchSection(
            children: [
              EventRunSwitchRow(
                key: const ValueKey<String>('event-sign-up-together'),
                title: l10n.hostEventSignUpTogetherTitle,
                subtitle: l10n.hostEventSignUpTogetherBody(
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

class EventRunNumberRow extends StatelessWidget {
  const EventRunNumberRow({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return CatchIndexRow(
      title: title,
      titleMaxLines: 3,
      onTap: null,
      end: CatchRowEnd.control(
        CatchStepper(
          value: value,
          min: min,
          max: max,
          enabled: onChanged != null,
          decreaseSemanticLabel: context.l10n.hostRunFewer(setting: title),
          increaseSemanticLabel: context.l10n.hostRunMore(setting: title),
          onChanged: onChanged == null
              ? null
              : (value) => onChanged(value.toInt()),
        ),
      ),
    );
  }
}

class EventRunSwitchRow extends StatelessWidget {
  const EventRunSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: title,
    titleMaxLines: 3,
    subtitle: subtitle,
    onTap: null,
    end: CatchRowEnd.control(
      CatchToggleInput(
        value: value,
        semanticLabel: title,
        contractExemption: 'Saved in the run settings the callable checks.',
        onChanged: onChanged,
      ),
    ),
  );
}
