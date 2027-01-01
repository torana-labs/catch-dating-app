import 'dart:async';

import 'package:catch_host_app/live/rehearsal/event_rehearsal_runtime_adapter.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_runtime_operation_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_steps_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_operation_change.dart';
import 'package:catch_live/domain/event_rehearsal_operations.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Practice for three things a host does around the night itself: checking
/// the guest list, asking a guest for details that are missing, and
/// suggesting a group change before publishing it. Every step is the
/// rehearsal's own command on made-up guests; nothing is sent.
class EventRehearsalStepsSection extends ConsumerStatefulWidget {
  const EventRehearsalStepsSection({super.key, required this.rehearsal});

  final EventRehearsalBootstrap rehearsal;

  @override
  ConsumerState<EventRehearsalStepsSection> createState() =>
      _EventRehearsalStepsSectionState();
}

class _EventRehearsalStepsSectionState
    extends ConsumerState<EventRehearsalStepsSection> {
  Set<String> _moving = const {};
  String? _target;

  EventRehearsalBootstrap get _rehearsal => widget.rehearsal;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final provider = eventRehearsalRuntimeOperationControllerProvider(
      _rehearsal.session.id,
    );
    final operation = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final open = operation.canSubmit;
    final roster = _rehearsal.rosterReview;
    final asking = eventRehearsalDetailRequests(_rehearsal);
    final groups = eventRehearsalGroupChoices(_rehearsal);
    final deadline = eventRehearsalDetailsDeadline(_rehearsal.session);
    final unitIds = _rehearsal.allocationReview?.unitIds ?? const <String>[];
    final proposals = [
      for (final proposal
          in _rehearsal.allocationReview?.proposals ??
              const <RehearsalAllocationProposal>[])
        if (proposal.status == RehearsalAllocationProposalStatus.pending &&
            proposal.baseRevision == _rehearsal.allocationReview!.revision)
          proposal,
    ];
    final labels = <String, String>{
      for (final unit in buildEventRehearsalRuntimeProjection(
        _rehearsal,
        practiceGuestLabel: l10n.hostEventRehearsalChooseGuest,
        latePracticeGuestLabel: l10n.hostEventRehearsalChooseGuest,
      ).layout.units)
        unit.id: unit.label,
    };
    final names = {
      for (final actor in _rehearsal.actors) actor.actorId: actor.displayName,
    };
    // A guest who left or was moved since is no longer part of the choice.
    final moving = _moving.intersection({
      for (final actor in groups) actor.actorId,
    });
    final target =
        eventRehearsalGroupFits(_rehearsal, moving: moving, unitId: _target)
        ? _target
        : null;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        if (operation.kind == RehearsalRuntimeOperationKind.step &&
            operation.error != null)
          CatchNotice.inline(
            key: const ValueKey<String>('rehearsal-step-failed'),
            tone: CatchNoticeTone.danger,
            body: operation.canRetry
                ? l10n.hostPracticeStepUnconfirmed
                : l10n.hostPracticeStepRefused,
            actions: [
              CatchNoticeAction(
                label: operation.canRetry
                    ? l10n.hostPracticeStepRetry
                    : l10n.hostPracticeStepContinue,
                onPressed: () => operation.canRetry
                    ? _quietly(controller.retry())
                    : ref.invalidate(provider),
              ),
            ],
          ),
        if (roster != null)
          CatchSection(
            key: const ValueKey<String>('rehearsal-list-check'),
            title: l10n.hostPracticeListTitle,
            children: [
              CatchStack(
                children: [
                  CatchText(
                    l10n.hostPracticeListCounts(
                      added: roster.importedCount,
                      repeated: roster.duplicateCount,
                      unclear: roster.ambiguousCount,
                      failed: roster.failedCount,
                    ),
                    tone: CatchTextTone.secondary,
                  ),
                  if (roster.status == RehearsalRosterStatus.pending)
                    CatchButton(
                      key: const ValueKey<String>('rehearsal-list-confirm'),
                      label: l10n.hostPracticeListConfirm,
                      fullWidth: true,
                      variant: CatchButtonVariant.secondary,
                      onPressed: open
                          ? () => _apply(
                              (id) => RehearsalRosterChange(
                                snapshot: _rehearsal,
                                clientActionId: id,
                              ),
                            )
                          : null,
                    )
                  else
                    CatchText(l10n.hostPracticeListDone),
                ],
              ),
            ],
          ),
        if (asking.isNotEmpty)
          CatchSection(
            key: const ValueKey<String>('rehearsal-details'),
            title: l10n.hostPracticeDetailsTitle,
            children: [
              CatchStack(
                children: [
                  CatchText(
                    l10n.hostPracticeDetailsBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                  for (final actor in asking)
                    CatchStack(
                      gap: CatchStackGap.g8,
                      children: [
                        CatchText(
                          l10n.hostPracticeDetailsMissing(
                            name: actor.displayName,
                            count: actor.requiredData!.missingFields.length,
                          ),
                        ),
                        if (actor.requiredData!.request?.status ==
                            RehearsalRequiredDataStatus.pending)
                          CatchText(
                            l10n.hostPracticeDetailsAsked,
                            variant: CatchTextVariant.bodySmall,
                            tone: CatchTextTone.secondary,
                          )
                        else
                          CatchButton(
                            key: ValueKey<String>(
                              'rehearsal-ask-${actor.actorId}',
                            ),
                            label: l10n.hostPracticeDetailsAsk(
                              name: actor.displayName,
                            ),
                            variant: CatchButtonVariant.secondary,
                            fullWidth: true,
                            onPressed: open && deadline != null
                                ? () => _apply(
                                    (id) => RehearsalRequiredDataChange(
                                      snapshot: _rehearsal,
                                      actorId: actor.actorId,
                                      fields: actor.requiredData!.missingFields,
                                      expiresAt: deadline,
                                      clientActionId: id,
                                    ),
                                  )
                                : null,
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        if (groups.isNotEmpty && unitIds.length > 1)
          CatchSection(
            key: const ValueKey<String>('rehearsal-group-change'),
            title: l10n.hostPracticeGroupsTitle,
            children: [
              CatchStack(
                children: [
                  CatchText(
                    l10n.hostPracticeGroupsBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                  CatchText(
                    l10n.hostPracticeGroupsWho,
                    variant: CatchTextVariant.labelAction,
                  ),
                  CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g8,
                    wrap: true,
                    children: [
                      for (final actor in groups)
                        CatchChip.choice(
                          key: ValueKey<String>(
                            'rehearsal-move-${actor.actorId}',
                          ),
                          label: actor.displayName,
                          selected: moving.contains(actor.actorId),
                          mode: CatchChipMode.multiple,
                          size: CatchChipSize.sm,
                          onPressed: open
                              ? () => setState(
                                  () => _moving = moving.contains(actor.actorId)
                                      ? moving.difference({actor.actorId})
                                      : {...moving, actor.actorId},
                                )
                              : null,
                        ),
                    ],
                  ),
                  if (moving.isNotEmpty) ...[
                    CatchText(
                      l10n.hostPracticeGroupsWhere,
                      variant: CatchTextVariant.labelAction,
                    ),
                    CatchStack(
                      direction: CatchStackDirection.row,
                      gap: CatchStackGap.g8,
                      wrap: true,
                      children: [
                        for (final unitId in unitIds)
                          CatchChip.choice(
                            key: ValueKey<String>('rehearsal-to-$unitId'),
                            label: labels[unitId] ?? unitId,
                            selected: unitId == target,
                            mode: CatchChipMode.single,
                            size: CatchChipSize.sm,
                            onPressed:
                                open &&
                                    eventRehearsalGroupFits(
                                      _rehearsal,
                                      moving: moving,
                                      unitId: unitId,
                                    )
                                ? () => setState(() => _target = unitId)
                                : null,
                          ),
                      ],
                    ),
                    CatchButton(
                      key: const ValueKey<String>('rehearsal-suggest-change'),
                      label: l10n.hostPracticeGroupsSuggest,
                      fullWidth: true,
                      variant: CatchButtonVariant.secondary,
                      onPressed: open && target != null
                          ? () => unawaited(_suggest(moving, target))
                          : null,
                    ),
                  ],
                  for (final proposal in proposals)
                    CatchStack(
                      gap: CatchStackGap.g8,
                      children: [
                        CatchText(
                          l10n.hostPracticeGroupsSuggested(
                            names: [
                              for (final id in proposal.attendeeIds)
                                names[id] ?? id,
                            ].join(', '),
                            group:
                                labels[proposal.targetUnitId] ??
                                proposal.targetUnitId,
                          ),
                        ),
                        CatchButton(
                          key: ValueKey<String>(
                            'rehearsal-publish-${proposal.id}',
                          ),
                          label: l10n.hostPracticeGroupsPublish,
                          fullWidth: true,
                          onPressed: open
                              ? () => _apply(
                                  (id) => RehearsalAllocationChange(
                                    snapshot: _rehearsal,
                                    decision: RehearsalPublishAllocation(
                                      proposal.id,
                                      controller.newDecisionId(),
                                    ),
                                    clientActionId: id,
                                  ),
                                )
                              : null,
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _suggest(Set<String> moving, String unitId) async {
    final saved = await _apply(
      (id) => RehearsalAllocationChange(
        snapshot: _rehearsal,
        decision: RehearsalProposeAllocation(moving.toList(), unitId),
        clientActionId: id,
      ),
    );
    if (saved && mounted) {
      setState(() {
        _moving = const {};
        _target = null;
      });
    }
  }

  /// Runs one step; a failure shows in the notice above, so it ends quietly.
  Future<bool> _apply(
    RehearsalOperationChange Function(String clientActionId) change,
  ) => _quietly(
    ref
        .read(
          eventRehearsalRuntimeOperationControllerProvider(
            _rehearsal.session.id,
          ).notifier,
        )
        .applyStep(snapshot: _rehearsal, change: change),
  );
}

Future<bool> _quietly(Future<Object?> command) =>
    command.then((_) => true, onError: (Object _) => false);
