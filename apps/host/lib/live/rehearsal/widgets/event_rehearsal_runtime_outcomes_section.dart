import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_outcome.dart';
import 'package:catch_live/domain/event_rehearsal_runtime_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What happens to each practice message, in order. What already happened
/// stays as it was.
class EventRehearsalRuntimeOutcomesSection extends StatelessWidget {
  const EventRehearsalRuntimeOutcomesSection({
    super.key,
    required this.draft,
    required this.editing,
    required this.consumedPrefix,
    required this.onChanged,
  });

  /// The most outcomes one practice run takes.
  static const _most = 6;
  final RehearsalRuntimeDraft draft;
  final bool editing;
  final int consumedPrefix;
  final ValueChanged<RehearsalRuntimeDraft> onChanged;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final outcomes = draft.outcomes;
    final choices = {
      for (final o in rehearsalOutcomeChoices) rehearsalOutcomeKey(o): o,
    };
    return CatchSection(
      title: l.hostEventRehearsalUpdatesScript,
      note: l.hostEventRehearsalUpdatesScriptBody,
      footer: !editing
          ? null
          : CatchStack(
              direction: CatchStackDirection.row,
              wrap: true,
              children: [
                if (outcomes.length < _most)
                  CatchButton(
                    key: const ValueKey('practice.addOutcome'),
                    label: l.hostEventRehearsalUpdatesAddOutcome,
                    variant: CatchButtonVariant.secondary,
                    onPressed: () => onChanged(
                      draft.copy(
                        outcomes: [...outcomes, rehearsalOutcomeChoices.first],
                      ),
                    ),
                  ),
                if (outcomes.length > 1 && outcomes.length > consumedPrefix)
                  CatchButton(
                    key: const ValueKey('practice.removeOutcome'),
                    label: l.hostEventRehearsalUpdatesRemoveOutcome,
                    variant: CatchButtonVariant.quiet,
                    onPressed: () => onChanged(
                      draft.copy(
                        outcomes: outcomes.sublist(0, outcomes.length - 1),
                      ),
                    ),
                  ),
              ],
            ),
      children: [
        for (final (index, outcome) in outcomes.indexed)
          if (!editing || index < consumedPrefix)
            CatchFactRow(
              label: l.hostEventRehearsalUpdatesAttempt(number: index + 1),
              value: index < consumedPrefix
                  ? '${rehearsalOutcomeLabel(l, outcome)}\n'
                        '${l.hostEventRehearsalUpdatesUsed}'
                  : rehearsalOutcomeLabel(l, outcome),
            )
          else
            CatchChoiceField<String>(
              key: ValueKey('practice.outcome.$index'),
              label: l.hostEventRehearsalUpdatesAttempt(number: index + 1),
              value: rehearsalOutcomeKey(outcome),
              options: [
                for (final MapEntry(:key, :value) in choices.entries)
                  CatchSelectionMenuItem(
                    value: key,
                    label: rehearsalOutcomeLabel(l, value),
                  ),
              ],
              onChanged: (key) => onChanged(
                draft.copy(outcomes: [...outcomes]..[index] = choices[key]!),
              ),
            ),
      ],
    );
  }
}

String rehearsalOutcomeLabel(
  AppLocalizations l,
  RehearsalDeliveryOutcome outcome,
) => switch (outcome) {
  RehearsalDeliveryConfirmed(:final result) => switch (result) {
    RehearsalConfirmedDelivery.delivered =>
      l.hostEventRehearsalUpdatesDelivered,
    RehearsalConfirmedDelivery.read => l.hostEventRehearsalUpdatesRead,
    RehearsalConfirmedDelivery.accepted => l.hostEventRehearsalUpdatesAccepted,
    RehearsalConfirmedDelivery.revoked => l.hostEventRehearsalUpdatesRevoked,
  },
  RehearsalDeliveryFailed(:final classification) => switch (classification) {
    RehearsalDeliveryFailure.technical => l.hostEventRehearsalUpdatesTechnical,
    RehearsalDeliveryFailure.policy => l.hostEventRehearsalUpdatesPolicy,
    RehearsalDeliveryFailure.suppressed =>
      l.hostEventRehearsalUpdatesSuppressed,
    RehearsalDeliveryFailure.invalidRecipient =>
      l.hostEventRehearsalUpdatesInvalidRecipient,
  },
  RehearsalDeliveryUnknown(:final reason) => switch (reason) {
    RehearsalDeliveryUncertainty.timeout => l.hostEventRehearsalUpdatesTimeout,
    RehearsalDeliveryUncertainty.connectionLost =>
      l.hostEventRehearsalUpdatesConnectionLost,
    RehearsalDeliveryUncertainty.workerInterrupted =>
      l.hostEventRehearsalUpdatesInterrupted,
  },
};
