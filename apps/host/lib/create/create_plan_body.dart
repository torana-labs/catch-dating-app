import 'dart:async';

import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/parts/event_plan_step_row.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/widgets/create_needs_section.dart';
import 'package:catch_host_app/create/widgets/create_photos_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Step four: what publishing still needs, if anything, then the plan, which
/// is optional: what it does, a ready plan
/// for the format while it is empty, the steps with their times, Add a step,
/// and Clear the plan. An edit
/// adds the route plan of a moving event in [trailing].
class CreatePlanBody extends StatelessWidget {
  const CreatePlanBody({
    super.key,
    required this.state,
    required this.onTemplate,
    required this.onBlank,
    required this.onEdit,
    required this.onAdd,
    this.onPlanVisible,
    this.onNeed,
    this.onRetryPhotos,
    this.showTitle = false,
    this.trailing = const <Widget>[],
  });

  final CreateFlowState state;
  final VoidCallback onTemplate;
  final VoidCallback onBlank;
  final ValueChanged<EventItineraryItem> onEdit;
  final VoidCallback onAdd;

  /// Guests see the plan; null hides the switch.
  final ValueChanged<bool>? onPlanVisible;

  /// Opens the field publishing still needs; null leaves the list out, for an
  /// event that is already published.
  final ValueChanged<CreateProblem>? onNeed;

  /// Sends the photos that did not go through before the event publishes.
  final VoidCallback? onRetryPhotos;
  final bool showTitle;

  /// Fields an edit adds under the steps.
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final steps = state.plan;
    final start = createMinutes(state.draft.eventLocalStartTime);
    final frozen = state.edit != null && !state.canChange;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        if (showTitle)
          CatchText(
            context.l10n.hostCreateStepTitle(step: CreateStep.plan.name),
            variant: CatchTextVariant.displaySection,
          ),
        if (onNeed case final onNeed?) ...[
          if (CreatePhotosRetryRow.isNeeded(state))
            CreatePhotosRetryRow(state: state, onRetry: onRetryPhotos),
          CreateNeedsSection(state: state, onNeed: onNeed),
        ],
        CatchText(
          context.l10n.hostCreatePlanIntro,
          tone: CatchTextTone.secondary,
        ),
        if (steps.isEmpty && !frozen)
          CatchButton(
            key: const ValueKey<String>('create-plan-template'),
            label: context.l10n.hostCreatePlanUseReady,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onTemplate,
          ),
        if (steps.isNotEmpty)
          CatchSection(
            children: [
              for (final step in steps)
                EventPlanStepRow(
                  key: ValueKey<String>('create-plan-step-${step.id}'),
                  step: step,
                  eventStartMinutes: start,
                  subtitle: switch (step.description) {
                    final String note when note.isNotEmpty =>
                      context.l10n.hostCreateStepMinutesNote(
                        minutes: step.durationMinutes ?? 0,
                        note: note,
                      ),
                    _ => context.l10n.hostCreateStepMinutes(
                      minutes: step.durationMinutes ?? 0,
                    ),
                  },
                  onEdit: frozen ? null : () => onEdit(step),
                ),
            ],
          ),
        CatchChoiceTile(
          key: const ValueKey<String>('create-plan-add'),
          variant: CatchChoiceTileVariant.add,
          title: context.l10n.hostCreateAddStep,
          contract: CatchContractConstraints
              .updatePrivateEventDetailsCallablePayloadDetailsItinerary,
          // A plan holds at most the event document's number of steps.
          onTap: frozen || steps.length >= _maxSteps ? null : onAdd,
        ),
        if (steps.isNotEmpty && !frozen)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CatchButton(
              key: const ValueKey<String>('create-plan-clear'),
              label: context.l10n.hostCreatePlanClear,
              variant: CatchButtonVariant.quiet,
              onPressed: () => unawaited(_clear(context)),
            ),
          ),
        if (onPlanVisible != null)
          CatchIndexRow(
            title: context.l10n.hostCreatePlanVisible,
            subtitle: context.l10n.hostCreatePlanVisibleBody,
            onTap: null,
            end: CatchRowEnd.control(
              CatchToggleInput(
                key: const ValueKey<String>('create-plan-visible'),
                value: state.planVisible,
                semanticLabel: context.l10n.hostCreatePlanVisible,
                contractExemption: 'An event detail saved when it publishes.',
                onChanged: onPlanVisible,
              ),
            ),
          ),
        ...trailing,
      ],
    );
  }

  /// Takes every step out, once the host says so: they can't be brought back.
  Future<void> _clear(BuildContext context) async {
    final l10n = context.l10n;
    final clears = await showCatchConfirmDialog(
      context: context,
      title: l10n.hostCreatePlanClearTitle,
      message: l10n.hostCreatePlanClearBody,
      confirmLabel: l10n.hostCreatePlanClear,
      danger: true,
      copy: catchDialogCopy(l10n),
    );
    if (clears ?? false) onBlank();
  }
}

final _maxSteps =
    CatchContractConstraints.eventDocumentItinerary.maxItems ?? 40;

/// A stored "HH:mm" as minutes after midnight.
int? createMinutes(String? localTime) {
  final parts = localTime?.split(':');
  if (parts == null || parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return hour * 60 + minute;
}

/// The format's starting plan: doors, the main part and goodbyes, sized to
/// the event's length.
List<EventItineraryItem> createPlanTemplate(
  AppLocalizations l10n,
  CreateFormat format,
  int durationMinutes,
) {
  final main = (durationMinutes - 50).clamp(20, 600);
  return [
    EventItineraryItem(
      id: 'doors',
      kind: EventItineraryKind.gather,
      offsetMinutes: 0,
      durationMinutes: 30,
      title: l10n.hostCreateDoorsAndHellos,
    ),
    EventItineraryItem(
      id: 'main',
      kind: EventItineraryKind.activity,
      offsetMinutes: 30,
      durationMinutes: main,
      title: l10n.hostCreateMainStep(format: format.name),
    ),
    EventItineraryItem(
      id: 'goodbyes',
      kind: EventItineraryKind.transition,
      offsetMinutes: 30 + main,
      durationMinutes: 20,
      title: l10n.hostCreateGoodbyes,
    ),
  ];
}
