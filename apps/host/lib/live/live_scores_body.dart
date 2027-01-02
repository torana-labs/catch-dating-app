import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/live_score_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Entering a round: the round as a title, then what the event records. That
/// is points for each team or side on court, a place for each, or a switch
/// for who finished. Points and places also show the standings if the host saves now (hidden from guests), Save
/// and Reveal to everyone, and what the reveal does on guests' phones. On
/// courts, between a scored round and the next one sent to phones, it shows
/// the standings with nothing to enter.
class HostLiveScoresBody extends StatelessWidget {
  const HostLiveScoresBody({
    super.key,
    required this.state,
    required this.entered,
    required this.onEnter,
    required this.onSave,
    required this.onReveal,
    this.onStopCountdown,
    required this.onRetry,
    this.saving = false,
    this.revealing = false,
    this.saveError,
    this.revealError,
  });

  final HostLiveScoresState state;

  /// What is entered for this round so far, by [HostLiveScoreSide.id].
  final Map<String, int> entered;
  final void Function(String sideId, int value) onEnter;
  final VoidCallback onSave;
  final VoidCallback onReveal;

  /// Stops a running reveal countdown so the round can be revealed again;
  /// null hides the button.
  final VoidCallback? onStopCountdown;
  final VoidCallback onRetry;
  final bool saving;
  final bool revealing;

  /// Why the last save, and the last reveal or stop, did not go through. Each
  /// stays over its button.
  final Object? saveError;
  final Object? revealError;

  /// The most points a team takes in one round.
  static const int maxPoints = 99;

  /// The preview shows the top three.
  static const int previewPlaces = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    switch (state.status) {
      case HostLiveScoresStatus.loading:
        return const CatchPageBody(child: CatchLoadingIndicator());
      case HostLiveScoresStatus.error:
        return CatchPageBody(
          child: CatchErrorState(
            title: l10n.hostLiveErrorTitle,
            message: l10n.hostLiveErrorBody,
            retryLabel: l10n.hostLiveRetry,
            onRetry: onRetry,
          ),
        );
      case HostLiveScoresStatus.ready:
        break;
    }
    final round = state.roundIndex + 1;
    final sides = state.sides;
    final entering = sides.isNotEmpty;
    final places = state.outcome == EventSuccessUnitOutcome.rank;
    // Who finished stays with the host team, so there is nothing to reveal.
    final finishes = state.outcome == EventSuccessUnitOutcome.completion;
    if (state.units.isEmpty) {
      return CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.section,
          children: [
            CatchEmptyState(
              icon: CatchIcons.people,
              title: state.courtSides != null
                  ? l10n.hostFormatsCourtsEmptyTitle
                  : state.outcome == EventSuccessUnitOutcome.score
                  ? l10n.hostLiveScoresTitle
                  : l10n.hostLiveViewResults,
              message: state.courtSides != null
                  ? l10n.hostFormatsCourtsEmptyBody
                  : state.outcome == EventSuccessUnitOutcome.completion
                  ? l10n.hostLiveResultsNone
                  : l10n.hostLiveScoresNone,
            ),
          ],
        ),
      );
    }
    final busy = saving || revealing;
    final reveal = state.revealRoundIndex;
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchStack(
            gap: CatchStackGap.g4,
            children: [
              if (entering)
                CatchText(
                  l10n.hostLiveScoresKicker(round: round),
                  variant: CatchTextVariant.labelKicker,
                  tone: CatchTextTone.secondary,
                ),
              CatchText(
                entering
                    ? l10n.hostLiveScoresEnter(round: round)
                    : places || finishes
                    ? l10n.hostLiveResultsAfter(round: state.roundIndex)
                    : l10n.hostLiveScoresAfter(round: state.roundIndex),
                variant: CatchTextVariant.displayTitle,
              ),
            ],
          ),
          if (entering)
            CatchSection(
              title: places
                  ? l10n.hostLivePlacesTitle
                  : finishes
                  ? l10n.hostLiveFinishersTitle
                  : null,
              children: [
                for (final side in sides)
                  CatchIndexRow(
                    key: ValueKey<String>('host-live-scores-${side.id}'),
                    title: side.label,
                    subtitle: switch ((side.courtIndex, side.total)) {
                      (final court?, _) => l10n.hostFormatsCourt(
                        number: court + 1,
                      ),
                      (_, final total?) when !places && !finishes =>
                        l10n.hostLiveScoresSoFar(total: numbers.format(total)),
                      _ => null,
                    },
                    onTap: null,
                    density: CatchIndexRowSize.compact,
                    end: CatchRowEnd.control(
                      finishes
                          ? CatchToggleInput(
                              value: state.valueFor(entered, side.id) == 1,
                              contractExemption:
                                  'Saved with its round, not as a field.',
                              semanticLabel: l10n.hostLiveFinishersToggle(
                                team: side.label,
                              ),
                              onChanged: busy
                                  ? null
                                  : (done) => onEnter(side.id, done ? 1 : 0),
                            )
                          : CatchStepper(
                              value: state.valueFor(entered, side.id),
                              min: places ? 1 : 0,
                              max: places ? sides.length : maxPoints,
                              enabled: !busy,
                              decreaseSemanticLabel: places
                                  ? l10n.hostLivePlacesHigher(team: side.label)
                                  : l10n.hostLiveScoresFewer(team: side.label),
                              increaseSemanticLabel: places
                                  ? l10n.hostLivePlacesLower(team: side.label)
                                  : l10n.hostLiveScoresMore(team: side.label),
                              onChanged: (value) =>
                                  onEnter(side.id, value.toInt()),
                            ),
                    ),
                  ),
              ],
            )
          else
            CatchSection(
              children: [
                for (final entry in state.standings)
                  LiveScoreRow(
                    key: ValueKey<String>('host-live-scores-${entry.unitId}'),
                    entry: entry,
                    total: !places,
                  ),
              ],
            ),
          if (entering && !finishes)
            CatchSurface(
              child: CatchStack(
                children: [
                  CatchText(
                    l10n.hostLiveScoresPreview,
                    variant: CatchTextVariant.titleRow,
                  ),
                  CatchSection(
                    children: [
                      for (final entry
                          in state.preview(entered).take(previewPlaces))
                        LiveScoreRow(
                          key: ValueKey<String>(
                            'host-live-scores-preview-${entry.unitId}',
                          ),
                          entry: entry,
                          total: !places,
                        ),
                    ],
                  ),
                  CatchText(
                    l10n.hostLiveScoresPrivate,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                ],
              ),
            ),
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              if (saveError case final error? when entering)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                ),
              if (entering)
                CatchButton(
                  label: l10n.hostLiveScoresSave(round: round),
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  status: saving
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: busy ? null : onSave,
                ),
              if (revealError case final error? when !finishes)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                ),
              if (!finishes)
                CatchButton(
                  label: state.countingDown
                      ? l10n.hostLiveScoresCountingDown
                      : l10n.hostLiveScoresReveal,
                  fullWidth: true,
                  status: revealing
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: busy || reveal == null || state.countingDown
                      ? null
                      : onReveal,
                ),
              if (state.countingDown && onStopCountdown != null)
                CatchButton(
                  key: const ValueKey<String>('host-live-scores-stop'),
                  label: l10n.hostLiveScoresStopCountdown,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: busy ? null : onStopCountdown,
                ),
            ],
          ),
          CatchText(
            finishes
                ? l10n.hostLiveFinishersPrivate
                : places
                ? l10n.hostLivePlacesReveal
                : state.countdownSeconds > 0
                ? l10n.hostLiveScoresRevealCountdown(
                    seconds: state.countdownSeconds,
                  )
                : l10n.hostLiveScoresRevealAtOnce,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
