import 'package:catch_host_app/live/assistance/event_assistance_participation_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_provider.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Marks one guest as here, on a break or gone home. A change that did not
/// get an answer keeps waiting for a retry, even after the sheet closes.
class EventAssistanceBreakSheet extends ConsumerWidget {
  const EventAssistanceBreakSheet({
    super.key,
    required this.scope,
    required this.guestName,
  });

  final EventAssistanceGuestScope scope;
  final String guestName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventAssistanceParticipationReviewProvider(scope);
    final page = ref.watch(query);
    final owner = eventAssistanceParticipationEditorProvider(scope);
    final state = ref.watch(owner);
    ref.listen(owner, (_, next) {
      if (next case EventParticipationForm(
        phase: EventParticipationEditorPhase.saved,
      )) {
        Navigator.of(context).pop();
      }
    });
    final form = switch (state) {
      final EventParticipationForm form => form,
      _ => null,
    };
    return PopScope(
      canPop: state.canDismiss,
      child: CatchSheet.standard(
        key: const ValueKey<String>('event-break-sheet'),
        title: guestName,
        child: switch (state) {
          EventParticipationUnavailable(:final error) =>
            CatchLocalizedErrorBanner(error),
          EventParticipationIdle() || EventParticipationForm() =>
            CatchAsyncBoundary<EventParticipationSession>(
              value: form == null ? page : AsyncData(form.review),
              initialLoadTimeout: null,
              onRetry: () => ref.read(query.notifier).reload(),
              loadingBuilder: (_) => const CatchLoadingIndicator(),
              errorBuilder: (_, error, _, retry) =>
                  CatchLocalizedErrorBanner(error, onRetry: retry),
              builder: (_, review) => _BreakChoices(
                review: review,
                form: form,
                editor: ref.read(owner.notifier),
                onReload: () => ref.read(query.notifier).reload(),
              ),
            ),
        },
      ),
    );
  }
}

class _BreakChoices extends StatelessWidget {
  const _BreakChoices({
    required this.review,
    required this.form,
    required this.editor,
    required this.onReload,
  });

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
    final phase = form?.phase ?? EventParticipationEditorPhase.choosing;
    final choosing = phase == EventParticipationEditorPhase.choosing;
    final stale =
        phase == EventParticipationEditorPhase.refreshRequired ||
        (choosing && !review.isCurrent);
    // Someone nobody has marked is simply here.
    final current =
        eventParticipationChoiceOf(view.participation) ??
        EventParticipationChoice.active;
    final choice = form?.choice ?? current;
    final canSelect = choosing && !stale && view.canChange;
    final returnPoints = view.returnPoints;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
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
                onTap: canSelect ? () => _select(option) : null,
              ),
          ],
        ),
        if (form != null && form.showsReturnPoint)
          CatchFieldLanes.single(
            child: CatchField<String>.select(
              copy: catchFieldCopy(l10n),
              key: const ValueKey<String>('event-break-return'),
              title: l10n.eventBreakReturn,
              contractExemption:
                  'The return point of the setParticipation command; only the '
                  'stops the server just listed are offered.',
              values: ['', for (final point in returnPoints) point.unitId],
              value: form.returnPointId ?? '',
              itemLabelBuilder: (id) => id.isEmpty
                  ? l10n.eventBreakReturnUnknown
                  : returnPoints.firstWhere((p) => p.unitId == id).label,
              onChanged: canSelect
                  ? (id) => editor.selectReturnPoint(
                      id == null || id.isEmpty ? null : id,
                    )
                  : null,
            ),
          ),
        if (!view.canChange)
          CatchText(l10n.eventBreakClosed, tone: CatchTextTone.secondary)
        else if (stale)
          CatchText(l10n.eventBreakChanged, tone: CatchTextTone.secondary)
        else if (phase == EventParticipationEditorPhase.retryRequired)
          CatchText(l10n.eventBreakUnconfirmed, tone: CatchTextTone.secondary),
        if (form?.error case final error?) CatchLocalizedErrorBanner(error),
        if (stale)
          CatchButton(
            key: const ValueKey<String>('event-break-reload'),
            label: l10n.eventBreakCheckAgain,
            fullWidth: true,
            onPressed: form == null ? onReload : editor.reload,
          )
        else if (phase == EventParticipationEditorPhase.retryRequired)
          CatchButton(
            key: const ValueKey<String>('event-break-retry'),
            label: l10n.eventBreakTryAgain,
            fullWidth: true,
            // The editor keeps the outcome, failure included, in its state.
            onPressed: () => editor.retry().ignore(),
          )
        else if (view.canChange)
          CatchButton(
            key: const ValueKey<String>('event-break-save'),
            label: l10n.eventBreakSave,
            fullWidth: true,
            status: phase == EventParticipationEditorPhase.submitting
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: form != null && form.canSubmit
                ? () => editor.submit().ignore()
                : null,
          ),
      ],
    );
  }
}
