import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Here, on a break or gone home, with the stop someone comes back at, and
/// the one button that fits where the change stands.
class EventAssistanceBreakForm extends StatelessWidget {
  const EventAssistanceBreakForm({
    super.key,
    required this.guestName,
    required this.review,
    required this.form,
    required this.editor,
    required this.onReload,
  });

  final String guestName;
  final EventParticipationSession review;

  /// Null until the host picks something.
  final EventParticipationForm? form;
  final EventAssistanceParticipationEditor editor;
  final VoidCallback onReload;

  void _select(EventParticipationChoice choice) {
    if (form == null) editor.open(review);
    editor.select(choice);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = review.view;
    final form = this.form;
    final phase = (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
      review.isCurrent,
    );
    // Someone nobody has marked is simply here.
    final choice =
        form?.choice ??
        eventParticipationChoiceOf(view.participation) ??
        EventParticipationChoice.active;
    final choosing = phase == EventAssistancePhase.ready && view.canChange;
    return EventAssistanceDecisionSheet(
      [
        CatchSection(
          dividers: CatchSectionPlacement.spaced,
          children: [
            for (final option in EventParticipationChoice.values)
              CatchChoiceTile(
                key: ValueKey<String>('event-break-${option.name}'),
                variant: CatchChoiceTileVariant.row,
                contractExemption:
                    'One state of the setParticipation command, which the '
                    'server checks whole.',
                title: switch (option) {
                  EventParticipationChoice.active => l10n.eventBreakHere,
                  EventParticipationChoice.temporaryBreak =>
                    l10n.eventBreakOnBreak,
                  EventParticipationChoice.departed => l10n.eventBreakGone,
                },
                subtitle: switch (option) {
                  EventParticipationChoice.active => l10n.eventBreakHereBody,
                  EventParticipationChoice.temporaryBreak =>
                    l10n.eventBreakOnBreakBody,
                  EventParticipationChoice.departed => l10n.eventBreakGoneBody,
                },
                selected: option == choice,
                onTap: () {
                  if (choosing) _select(option);
                },
              ),
          ],
        ),
        if (form != null && form.showsReturnPoint)
          CatchSection(
            children: [
              CatchChoiceField<String>(
                key: const ValueKey<String>('event-break-return'),
                label: l10n.eventBreakReturn,
                value: form.returnPointId ?? '',
                options: [
                  CatchSelectionMenuItem(
                    value: '',
                    label: l10n.eventBreakReturnUnknown,
                  ),
                  for (final point in view.returnPoints)
                    CatchSelectionMenuItem(
                      value: point.unitId,
                      label: point.label,
                    ),
                ],
                onChanged: (id) {
                  if (choosing) {
                    editor.selectReturnPoint(
                      id == null || id.isEmpty ? null : id,
                    );
                  }
                },
              ),
            ],
          ),
      ],
      key: const ValueKey<String>('event-break-sheet'),
      title: guestName,
      phase: phase,
      readOnly: view.canChange ? null : l10n.eventBreakClosed,
      save: CatchDockAction(
        key: const ValueKey<String>('event-break-save'),
        label: l10n.eventBreakSave,
        onPressed: form != null && form.canSubmit
            // The editor keeps the outcome, failure included, in its state.
            ? () => editor.submit().ignore()
            : null,
      ),
      onRetry: () => editor.retry().ignore(),
      onReload: form == null ? onReload : editor.reload,
      onDone: () => Navigator.of(context).pop(),
      error: form?.error,
      retryLabel: l10n.eventBreakTryAgain,
      unconfirmed: l10n.eventBreakUnconfirmed,
      changed: l10n.eventBreakChanged,
    );
  }
}
