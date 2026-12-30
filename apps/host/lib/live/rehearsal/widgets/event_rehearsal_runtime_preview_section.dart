import 'package:catch_host_app/live/assistance/event_assistance_runtime_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_outcome.dart';
import 'package:catch_live/domain/event_rehearsal_runtime_draft.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The channels a practice tries, as a fact, and its synthetic receipts.
class EventRehearsalRuntimePreviewSection extends StatelessWidget {
  const EventRehearsalRuntimePreviewSection({
    super.key,
    required this.draft,
    required this.enabled,
    required this.consumedPrefix,
    required this.onChanged,
    required this.showOutcomes,
  });
  final RehearsalRuntimeDraft draft;
  final bool enabled, showOutcomes;
  final int consumedPrefix;
  final ValueChanged<RehearsalRuntimeDraft> onChanged;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final choices = {
      for (final o in rehearsalOutcomeChoices) rehearsalOutcomeKey(o): o,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!showOutcomes) ...[
          CatchText(
            l.hostEventRehearsalUpdatesChannels,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          gapH16,
          if (CatchFilled.of(draft.routes) case final routes?)
            CatchSection(
              children: [
                for (final (index, route) in routes.indexed)
                  CatchField.content(
                    copy: catchFieldCopy(l),
                    title: runtimeOrderLabel(l, index),
                    body: runtimeRouteLabel(l, route),
                  ),
              ],
            ),
        ],
        if (showOutcomes) ...[
          CatchText(
            l.hostEventRehearsalUpdatesScript,
            variant: CatchTextVariant.titleRow,
          ),
          gapH8,
          CatchText(
            l.hostEventRehearsalUpdatesScriptBody,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          gapH16,
          if (CatchFilled.of(draft.outcomes) case final outcomes?)
            CatchSection(
              children: [
                for (final item in outcomes.indexed)
                  if (!enabled || item.$1 < consumedPrefix)
                    CatchField.content(
                      copy: catchFieldCopy(l),
                      title: l.hostEventRehearsalUpdatesAttempt(
                        number: item.$1 + 1,
                      ),
                      bodyMaxLines: 8,
                      body:
                          '${rehearsalOutcomeLabel(l, item.$2)}${item.$1 < consumedPrefix ? '\n${l.hostEventRehearsalUpdatesUsed}' : ''}',
                    )
                  else
                    CatchField<String>.select(
                      copy: catchFieldCopy(l),
                      key: ValueKey('practice.outcome.${item.$1}'),
                      title: l.hostEventRehearsalUpdatesAttempt(
                        number: item.$1 + 1,
                      ),
                      helperText: item.$1 < consumedPrefix
                          ? l.hostEventRehearsalUpdatesUsed
                          : null,
                      contractExemption:
                          'Closed synthetic receipt union; consumed outcomes cannot be changed and the script is bounded to six entries.',
                      values: choices.keys.toList(),
                      value: rehearsalOutcomeKey(item.$2),
                      itemLabelBuilder: (key) =>
                          rehearsalOutcomeLabel(l, choices[key]!),
                      onChanged: enabled && item.$1 >= consumedPrefix
                          ? (key) {
                              if (key == null) return;
                              final next = [...draft.outcomes];
                              next[item.$1] = choices[key]!;
                              onChanged(draft.copy(outcomes: next));
                            }
                          : null,
                      states: {
                        if (!enabled || item.$1 < consumedPrefix)
                          WidgetState.disabled,
                      },
                    ),
              ],
            ),
          if (enabled && draft.outcomes.length < 6)
            CatchButton(
              key: const ValueKey('practice.addOutcome'),
              label: l.hostEventRehearsalUpdatesAddOutcome,
              variant: CatchButtonVariant.quiet,
              onPressed: () => onChanged(
                draft.copy(
                  outcomes: [...draft.outcomes, rehearsalOutcomeChoices.first],
                ),
              ),
            ),
          if (enabled &&
              draft.outcomes.length > 1 &&
              draft.outcomes.length > consumedPrefix)
            CatchButton(
              key: const ValueKey('practice.removeOutcome'),
              label: l.hostEventRehearsalUpdatesRemoveOutcome,
              variant: CatchButtonVariant.quiet,
              onPressed: () => onChanged(
                draft.copy(
                  outcomes: draft.outcomes.sublist(
                    0,
                    draft.outcomes.length - 1,
                  ),
                ),
              ),
            ),
        ],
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
