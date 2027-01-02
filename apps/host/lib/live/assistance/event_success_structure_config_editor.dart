import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _StructureField { unitCount, unitSize, meetings }

/// How the room is split: into what, how many, and who goes with whom.
class EventSuccessStructureConfigEditor extends StatelessWidget {
  const EventSuccessStructureConfigEditor({
    super.key,
    required this.value,
    required this.targetAttendeeCount,
    required this.enabled,
    required this.onChanged,
    this.sectionTitle,
  });

  final EventSuccessStructureConfig value;
  final int targetAttendeeCount;
  final bool enabled;
  final ValueChanged<EventSuccessStructureConfig> onChanged;
  final String? sectionTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final grouped = value.unitKind != EventSuccessUnitKind.wholeGroup;
    final estimatedUnitCount = value.estimatedUnitCount(targetAttendeeCount);
    return CatchFormScope(
      limits: {
        _StructureField.unitCount: CatchContractConstraints
            .eventSuccessPlanDocumentStructureConfigUnitCount
            .limits,
        _StructureField.unitSize: CatchContractConstraints
            .eventSuccessPlanDocumentStructureConfigUnitSize
            .limits,
        _StructureField.meetings: CatchContractConstraints
            .eventSuccessPlanDocumentStructureConfigMaxPairMeetings
            .limits,
      },
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          if (!enabled)
            CatchNotice.inline(
              tone: CatchNoticeTone.neutral,
              body: l10n
                  .eventSuccessEventSuccessStructureConfigEditorTextStructureIsLockedOnce,
            ),
          CatchSection(
            title:
                sectionTitle ??
                l10n.eventSuccessEventSuccessStructureConfigEditorTextGroupPeopleInto,
            children: [
              for (final kind in EventSuccessUnitKind.values)
                CatchChoiceRow(
                  key: ValueKey('structure.kind.${kind.name}'),
                  title: kind.label,
                  support: kind.setupHint,
                  selected: kind == value.unitKind,
                  onTap: enabled ? () => onChanged(_withUnitKind(kind)) : null,
                ),
            ],
          ),
          if (value.unitKind.supportsUnitCount)
            CatchSection(
              title: value.unitKind.countLabel,
              dividers: CatchSectionPlacement.none,
              footer: CatchText(
                value.unitCount != null
                    ? l10n.eventSuccessEventSuccessStructureConfigEditorDetailSetTheNumberYourselfOrLetCatchWorkItOutFromAttendance
                    : l10n.eventSuccessEventSuccessStructureConfigEditorTextAutoAboutEstimatedunitcountTolowercase(
                        estimatedUnitCount: estimatedUnitCount,
                        toLowerCase: value.unitKind.label.toLowerCase(),
                        targetAttendeeCount: targetAttendeeCount,
                      ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              children: [
                CatchPageTabBar<bool>.segmented(
                  key: const ValueKey('structure.count'),
                  label: value.unitKind.countLabel,
                  selected: value.unitCount != null,
                  options: [
                    CatchOption(
                      value: false,
                      label: l10n
                          .eventSuccessEventSuccessStructureConfigEditorLabelAuto,
                    ),
                    CatchOption(
                      value: true,
                      label: l10n
                          .eventSuccessEventSuccessStructureConfigEditorLabelFixed,
                    ),
                  ],
                  onChanged: enabled
                      ? (fixed) => onChanged(
                          value.copyWith(
                            unitCount: fixed ? estimatedUnitCount : null,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          if (grouped)
            CatchSection(
              footer: CatchText(
                l10n.eventSuccessEventSuccessStructureConfigEditorTextCatchUsesThisWhenItBuildsTheGroups,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              children: [
                if (value.unitCount case final count?
                    when value.unitKind.supportsUnitCount)
                  CatchStepperField(
                    title: value.unitKind.countLabel,
                    field: _StructureField.unitCount,
                    value: count,
                    // A room takes fewer than a plan could hold.
                    min: 1,
                    max: 40,
                    decreaseSemanticLabel: l10n
                        .eventSuccessEventSuccessStructureConfigEditorSemanticDecreaseUnitCount,
                    increaseSemanticLabel: l10n
                        .eventSuccessEventSuccessStructureConfigEditorSemanticIncreaseUnitCount,
                    onChanged: enabled
                        ? (count) => onChanged(value.copyWith(unitCount: count))
                        : null,
                  ),
                CatchStepperField(
                  title: value.unitKind.peoplePerLabel,
                  field: _StructureField.unitSize,
                  value: value.unitSize,
                  min: 2,
                  max: 12,
                  decreaseSemanticLabel: l10n
                      .eventSuccessEventSuccessStructureConfigEditorSemanticDecreasePeoplePerUnit,
                  increaseSemanticLabel: l10n
                      .eventSuccessEventSuccessStructureConfigEditorSemanticIncreasePeoplePerUnit,
                  onChanged: enabled
                      ? (size) => onChanged(value.copyWith(unitSize: size))
                      : null,
                ),
                for (final attribute in _offeredAttributes(value))
                  CatchChoiceField<EventSuccessAttributeObjective>(
                    key: ValueKey(
                      'eventSuccessAttributeObjective-${attribute.name}',
                    ),
                    label: attribute.label,
                    value: value.objectiveFor(attribute),
                    options: [
                      for (final objective
                          in EventSuccessAttributeObjective.values)
                        CatchSelectionMenuItem(
                          value: objective,
                          label: _objectiveLabel(context, objective),
                        ),
                    ],
                    onChanged: enabled
                        ? (picked) =>
                              onChanged(value.withObjective(attribute, picked!))
                        : null,
                  ),
                CatchChoiceField<EventSuccessArrivalGroupPolicy>(
                  key: const ValueKey('eventSuccessArrivalGroupPolicy'),
                  label:
                      l10n.eventSuccessStructureConfigEditorArrivalGroupsTitle,
                  value: value.effectiveArrivalGroupPolicy,
                  options: [
                    for (final policy in EventSuccessArrivalGroupPolicy.values)
                      CatchSelectionMenuItem(
                        value: policy,
                        label: _arrivalGroupLabel(context, policy),
                      ),
                  ],
                  help: l10n.eventSuccessStructureConfigEditorArrivalGroupsBody,
                  onChanged: enabled
                      ? (picked) => onChanged(
                          value.copyWith(arrivalGroupPolicy: picked!),
                        )
                      : null,
                ),
              ],
            ),
          if (grouped && _sensitiveSelected(value))
            CatchNotice.inline(
              key: const ValueKey('eventSuccessSensitiveAttributeConsent'),
              title:
                  l10n.eventSuccessStructureConfigEditorSensitiveConsentTitle,
              body: l10n.eventSuccessStructureConfigEditorSensitiveConsentBody,
              tone: CatchNoticeTone.neutral,
              icon: CatchIcons.protected,
            ),
          if (value.rotates)
            CatchSection(
              footer: CatchText(
                l10n.eventSuccessEventSuccessStructureConfigEditorDetailOnlyUsedWhenThereAreMoreRoundsThanPeopleToMeet,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              children: [
                CatchChoiceField<EventSuccessRotationRepeatStrategy>(
                  label: l10n
                      .eventSuccessEventSuccessStructureConfigEditorTextMeetingTheSamePersonAgain,
                  value: value.rotationRepeatStrategy,
                  options: [
                    for (final strategy
                        in EventSuccessRotationRepeatStrategy.values)
                      CatchSelectionMenuItem(
                        value: strategy,
                        label: strategy.label,
                      ),
                  ],
                  onChanged: enabled
                      ? (picked) => onChanged(
                          value.copyWith(rotationRepeatStrategy: picked!),
                        )
                      : null,
                ),
                CatchStepperField(
                  title: l10n
                      .eventSuccessEventSuccessStructureConfigEditorLabelMaxTimesTheSamePairMeets,
                  field: _StructureField.meetings,
                  value: value.maxPairMeetings,
                  decreaseSemanticLabel: l10n
                      .eventSuccessEventSuccessStructureConfigEditorSemanticDecreaseMeetingsPerPair,
                  increaseSemanticLabel: l10n
                      .eventSuccessEventSuccessStructureConfigEditorSemanticIncreaseMeetingsPerPair,
                  onChanged: enabled
                      ? (most) =>
                            onChanged(value.copyWith(maxPairMeetings: most))
                      : null,
                ),
              ],
            ),
        ],
      ),
    );
  }

  EventSuccessStructureConfig _withUnitKind(EventSuccessUnitKind kind) {
    return switch (kind) {
      EventSuccessUnitKind.wholeGroup => value.copyWith(
        unitKind: kind,
        unitSize: targetAttendeeCount,
        unitCount: 1,
        rotationIntervalMinutes: null,
        balanceActivityAttributes: const [],
        clusterActivityAttributes: const [],
        coverActivityAttributes: const [],
      ),
      EventSuccessUnitKind.pods => value.copyWith(
        unitKind: kind,
        unitSize: value.unitSize.clamp(3, 8).toInt(),
        unitCount: null,
        rotationIntervalMinutes: null,
      ),
      EventSuccessUnitKind.pairs => value.copyWith(
        unitKind: kind,
        unitSize: 2,
        unitCount: null,
        rotationIntervalMinutes: value.rotationIntervalMinutes ?? 15,
      ),
      EventSuccessUnitKind.teams => value.copyWith(
        unitKind: kind,
        unitSize: value.unitSize.clamp(3, 8).toInt(),
        unitCount: null,
        rotationIntervalMinutes: value.rotationIntervalMinutes,
      ),
      EventSuccessUnitKind.tables => value.copyWith(
        unitKind: kind,
        unitSize: value.unitSize.clamp(3, 8).toInt(),
        unitCount: value.unitCount,
        rotationIntervalMinutes: value.rotationIntervalMinutes ?? 30,
      ),
    };
  }
}

/// Activity signals are always offered. Sensitive profile signals (gender,
/// age band) are offered to pair, team and table formats, never selected by
/// default, and stay visible on any format once this event opted in, so a
/// saved choice can be removed (docs/plans/assignment_engine_ui_spec.md).
List<EventSuccessActivityAssignmentAttribute> _offeredAttributes(
  EventSuccessStructureConfig config,
) {
  final selected = {
    ...config.balanceActivityAttributes,
    ...config.clusterActivityAttributes,
    ...config.coverActivityAttributes,
  };
  return EventSuccessActivityAssignmentAttribute.values
      .where(
        (attribute) =>
            !attribute.sensitive ||
            selected.contains(attribute) ||
            config.unitKind.offersSensitiveAttributes,
      )
      .toList(growable: false);
}

bool _sensitiveSelected(EventSuccessStructureConfig config) => [
  ...config.balanceActivityAttributes,
  ...config.clusterActivityAttributes,
  ...config.coverActivityAttributes,
].any((attribute) => attribute.sensitive);

String _objectiveLabel(
  BuildContext context,
  EventSuccessAttributeObjective objective,
) => switch (objective) {
  EventSuccessAttributeObjective.none =>
    context.l10n.eventSuccessStructureConfigEditorObjectiveNone,
  EventSuccessAttributeObjective.balance =>
    context.l10n.eventSuccessStructureConfigEditorObjectiveBalance,
  EventSuccessAttributeObjective.cluster =>
    context.l10n.eventSuccessStructureConfigEditorObjectiveCluster,
  EventSuccessAttributeObjective.cover =>
    context.l10n.eventSuccessStructureConfigEditorObjectiveCover,
};

String _arrivalGroupLabel(
  BuildContext context,
  EventSuccessArrivalGroupPolicy policy,
) => switch (policy) {
  EventSuccessArrivalGroupPolicy.keepTogether =>
    context.l10n.eventSuccessStructureConfigEditorArrivalGroupsKeepTogether,
  EventSuccessArrivalGroupPolicy.spread =>
    context.l10n.eventSuccessStructureConfigEditorArrivalGroupsSpread,
  EventSuccessArrivalGroupPolicy.ignore =>
    context.l10n.eventSuccessStructureConfigEditorArrivalGroupsIgnore,
};
