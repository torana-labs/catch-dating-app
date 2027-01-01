import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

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
    final estimatedUnitCount = value.estimatedUnitCount(targetAttendeeCount);
    final supportsUnitCount = value.unitKind.supportsUnitCount;
    final autoUnitCountSummary = supportsUnitCount
        ? context.l10n
              .eventSuccessEventSuccessStructureConfigEditorTextAutoAboutEstimatedunitcountTolowercase(
                estimatedUnitCount: estimatedUnitCount,
                toLowerCase: value.unitKind.label.toLowerCase(),
                targetAttendeeCount: targetAttendeeCount,
              )
        : context
              .l10n
              .eventSuccessEventSuccessStructureConfigEditorTextOneSharedGroupFor;

    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        if (!enabled)
          CatchSection(
            children: [
              CatchField.read(
                copy: catchFieldCopy(context.l10n),
                title: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorTextStructureIsLockedOnce,
                icon: CatchIcons.locked,
              ),
            ],
          ),
        CatchSection(
          title: sectionTitle,
          children: [
            CatchChoiceField<EventSuccessUnitKind>(
              key: const ValueKey('eventSuccessUnitKind'),
              label: context
                  .l10n
                  .eventSuccessEventSuccessStructureConfigEditorTextGroupPeopleInto,
              value: value.unitKind,
              options: [
                for (final kind in EventSuccessUnitKind.values)
                  CatchSelectionMenuItem(
                    value: kind,
                    label: kind.label,
                    sublabel: kind.setupHint,
                  ),
              ],
              help: value.unitKind.setupHint,
              onChanged: enabled
                  ? (kind) => onChanged(_withUnitKind(kind!))
                  : null,
            ),
            if (value.unitKind != EventSuccessUnitKind.wholeGroup)
              CatchStepperField(
                title: value.unitKind.peoplePerLabel,
                contract: CatchContractConstraints
                    .eventSuccessPlanDocumentStructureConfigUnitSize,
                help: context.l10n
                    .eventSuccessEventSuccessStructureConfigEditorDetailTargetSizeForEach(
                      singularLabel: value.unitKind.singularLabel,
                    ),
                value: value.unitSize,
                min: 2,
                max: 12,
                decreaseSemanticLabel: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorSemanticDecreasePeoplePerUnit,
                increaseSemanticLabel: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorSemanticIncreasePeoplePerUnit,
                onChanged: enabled
                    ? (number) =>
                          onChanged(value.copyWith(unitSize: number.toInt()))
                    : null,
              ),
            if (supportsUnitCount)
              CatchChoiceField<bool>(
                key: const ValueKey('eventSuccessUnitCountMode'),
                label: value.unitKind.countLabel,
                value: value.unitCount != null,
                options: [
                  CatchSelectionMenuItem(
                    value: false,
                    label: context
                        .l10n
                        .eventSuccessEventSuccessStructureConfigEditorLabelAuto,
                    sublabel: autoUnitCountSummary,
                  ),
                  CatchSelectionMenuItem(
                    value: true,
                    label: context
                        .l10n
                        .eventSuccessEventSuccessStructureConfigEditorLabelFixed,
                    sublabel: context
                        .l10n
                        .eventSuccessEventSuccessStructureConfigEditorDetailSetTheNumberYourselfOrLetCatchWorkItOutFromAttendance,
                  ),
                ],
                help: value.unitCount == null ? autoUnitCountSummary : null,
                onChanged: enabled
                    ? (fixed) => onChanged(
                        value.copyWith(
                          unitCount: fixed! ? estimatedUnitCount : null,
                        ),
                      )
                    : null,
              ),
            if (supportsUnitCount && value.unitCount != null)
              CatchStepperField(
                title: value.unitKind.countLabel,
                contract: CatchContractConstraints
                    .eventSuccessPlanDocumentStructureConfigUnitCount,
                help: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorDetailSetTheNumberYourselfOrLetCatchWorkItOutFromAttendance,
                value: value.unitCount ?? estimatedUnitCount,
                min: 1,
                max: 40,
                decreaseSemanticLabel: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorSemanticDecreaseUnitCount,
                increaseSemanticLabel: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorSemanticIncreaseUnitCount,
                onChanged: enabled
                    ? (number) =>
                          onChanged(value.copyWith(unitCount: number.toInt()))
                    : null,
              ),
            if (value.rotates) ...[
              CatchChoiceField<EventSuccessRotationRepeatStrategy>(
                label: context
                    .l10n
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
                title: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorLabelMaxTimesTheSamePairMeets,
                contract: CatchContractConstraints
                    .eventSuccessPlanDocumentStructureConfigMaxPairMeetings,
                help: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorDetailOnlyUsedWhenThereAreMoreRoundsThanPeopleToMeet,
                value: value.maxPairMeetings,
                min: 1,
                max: 10,
                decreaseSemanticLabel: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorSemanticDecreaseMeetingsPerPair,
                increaseSemanticLabel: context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorSemanticIncreaseMeetingsPerPair,
                onChanged: enabled
                    ? (number) => onChanged(
                        value.copyWith(maxPairMeetings: number.toInt()),
                      )
                    : null,
              ),
            ],
          ],
        ),
        if (value.unitKind != EventSuccessUnitKind.wholeGroup) ...[
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                context
                    .l10n
                    .eventSuccessEventSuccessStructureConfigEditorTextCatchUsesThisWhenItBuildsTheGroups,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              CatchSection(
                children: [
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
                          ? (picked) => onChanged(
                              value.withObjective(attribute, picked!),
                            )
                          : null,
                    ),
                  CatchChoiceField<EventSuccessArrivalGroupPolicy>(
                    key: const ValueKey('eventSuccessArrivalGroupPolicy'),
                    label: context
                        .l10n
                        .eventSuccessStructureConfigEditorArrivalGroupsTitle,
                    value: value.effectiveArrivalGroupPolicy,
                    options: [
                      for (final policy
                          in EventSuccessArrivalGroupPolicy.values)
                        CatchSelectionMenuItem(
                          value: policy,
                          label: _arrivalGroupLabel(context, policy),
                        ),
                    ],
                    help: context
                        .l10n
                        .eventSuccessStructureConfigEditorArrivalGroupsBody,
                    onChanged: enabled
                        ? (picked) => onChanged(
                            value.copyWith(arrivalGroupPolicy: picked!),
                          )
                        : null,
                  ),
                ],
              ),
            ],
          ),
          if (_sensitiveSelected(value))
            CatchSection(
              children: [
                CatchField.read(
                  copy: catchFieldCopy(context.l10n),
                  key: const ValueKey('eventSuccessSensitiveAttributeConsent'),
                  title: context
                      .l10n
                      .eventSuccessStructureConfigEditorSensitiveConsentTitle,
                  body: context
                      .l10n
                      .eventSuccessStructureConfigEditorSensitiveConsentBody,
                  bodyMaxLines: 4,
                  icon: CatchIcons.protected,
                ),
              ],
            ),
        ],
      ],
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
