import 'dart:async';

import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_requirements.dart';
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
    final l10n = context.l10n;
    final steps = state.plan;
    final locked = state.locked;
    final start = createMinutes(state.draft.eventLocalStartTime);
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        if (showTitle)
          CatchText(
            l10n.hostCreateStepTitle(step: CreateStep.plan.name),
            variant: CatchTextVariant.displaySection,
          ),
        if (onNeed case final onNeed?) ...[
          if (CreatePhotosRetryRow.isNeeded(state))
            CreatePhotosRetryRow(state: state, onRetry: onRetryPhotos),
          if (createNeeds(state).isNotEmpty)
            CreateNeedsSection(state: state, onNeed: onNeed),
        ],
        CatchText(l10n.hostCreatePlanIntro, tone: CatchTextTone.secondary),
        if (steps.isEmpty && !locked)
          CatchButton(
            key: const ValueKey<String>('create-plan-template'),
            label: l10n.hostCreatePlanUseReady,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onTemplate,
          ),
        if (steps.isNotEmpty || !locked)
          CatchSection(
            // A plan holds at most the event document's number of steps.
            more: locked || steps.length >= _maxSteps
                ? null
                : CatchSectionMore(
                    key: const ValueKey<String>('create-plan-add'),
                    label: l10n.hostCreateAddStep,
                    onPressed: onAdd,
                  ),
            children: [
              if (steps.isNotEmpty)
                CatchTimelineList(
                  // Nothing has started, so no step is next: each says what it
                  // is.
                  copy: CatchTimelineListCopy(
                    done: l10n.hostRequestsStepDone,
                    current: l10n.hostRequestsStepNow,
                    next: l10n.hostCreatePlanStep,
                  ),
                  steps: [
                    for (final step in steps)
                      CatchSectionStep(
                        title: step.title,
                        time: start == null
                            ? null
                            : _clock(start + step.offsetMinutes),
                        subtitle: switch (step.description) {
                          final String note when note.isNotEmpty =>
                            l10n.hostCreateStepMinutesNote(
                              minutes: step.durationMinutes ?? 0,
                              note: note,
                            ),
                          _ => l10n.hostCreateStepMinutes(
                            minutes: step.durationMinutes ?? 0,
                          ),
                        },
                        status: CatchSectionStepStatus.next,
                        onTap: locked ? null : () => onEdit(step),
                      ),
                  ],
                ),
            ],
          ),
        if (onPlanVisible != null || (steps.isNotEmpty && !locked))
          CatchSection(
            children: [
              if (onPlanVisible != null)
                CatchSettingRow(
                  key: const ValueKey<String>('create-plan-visible'),
                  title: l10n.hostCreatePlanVisible,
                  support: l10n.hostCreatePlanVisibleBody,
                  value: state.planVisible,
                  contractExemption: 'An event detail saved when it publishes.',
                  onChanged: onPlanVisible,
                ),
              if (steps.isNotEmpty && !locked)
                CatchLinkRow(
                  key: const ValueKey<String>('create-plan-clear'),
                  title: l10n.hostCreatePlanClear,
                  destructive: true,
                  onTap: () => unawaited(_clear(context)),
                ),
            ],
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

/// Minutes after midnight on a phone's clock face, such as 7:30.
String _clock(int minutes) {
  final hour = minutes ~/ 60 % 12;
  return '${hour == 0 ? 12 : hour}:${'${minutes % 60}'.padLeft(2, '0')}';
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
