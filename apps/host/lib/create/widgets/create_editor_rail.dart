import 'package:catch_events/parts/event_draft_poster.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_preview.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The desktop editor's step list: the step that is open, and a mark on the
/// ones with nothing left to set.
class CreateStepRail extends StatelessWidget {
  const CreateStepRail({super.key, required this.state, required this.onStep});

  final CreateFlowState state;
  final ValueChanged<CreateStep> onStep;

  static const steps = [
    CreateStep.basics,
    CreateStep.when,
    CreateStep.tickets,
    CreateStep.plan,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final waiting = {for (final need in createNeeds(state)) ?need.step};
    if (state.plan.isEmpty) waiting.add(CreateStep.plan);
    return CatchTimelineList(
      copy: CatchTimelineListCopy(
        done: l10n.hostRequestsStepDone,
        current: l10n.hostRequestsStepNow,
        next: l10n.hostRequestsStepNext,
      ),
      steps: [
        for (final step in steps)
          CatchSectionStep(
            title: l10n.hostCreateRailTitle(step: step.name),
            subtitle: switch (step) {
              CreateStep.basics => l10n.hostCreateRailNoteBasics,
              CreateStep.plan => l10n.hostCreateRailNotePlan,
              _ => null,
            },
            status: step == state.step
                ? CatchSectionStepStatus.current
                : waiting.contains(step)
                ? CatchSectionStepStatus.next
                : CatchSectionStepStatus.done,
            onTap: () => onStep(step),
          ),
      ],
    );
  }
}

/// The desktop editor's live preview: the poster as guests will see it,
/// following the form, and what is still to set before publishing.
class CreateEditorPreview extends StatelessWidget {
  const CreateEditorPreview({
    super.key,
    required this.state,
    required this.stillToSet,
  });

  final CreateFlowState state;

  /// What publishing still needs, already in words.
  final List<String> stillToSet;

  @override
  Widget build(BuildContext context) {
    final preview = CreatePreview.of(context, state);
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: context.l10n.hostCreateWhatGuestsSee,
          dividers: CatchSectionPlacement.none,
          footer: CatchText(
            context.l10n.hostCreatePreviewNote,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            EventDraftPoster(
              draft: state.draft,
              untitled: context.l10n.hostCreateUntitled,
              formatLabel: preview.formatLabel,
              when: preview.when,
              place: preview.place,
              counts: preview.counts,
            ),
          ],
        ),
        // The plan step lists what is left itself, each opening its field.
        if (state.edit == null &&
            (state.step != CreateStep.plan || stillToSet.isEmpty))
          CatchSection(
            title: context.l10n.hostCreateStillToSet,
            children: [
              CatchText(
                stillToSet.isEmpty
                    ? context.l10n.hostCreateNothingToSet
                    : stillToSet.join(' · '),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
      ],
    );
  }
}
