import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_live/parts/live_score_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Entering a round: the round as a title, a stepper per team or per side
/// on court, the standings if the host saves now (hidden from guests), Save
/// and Reveal to everyone, and what the reveal does on guests' phones. On
/// courts, between a scored round and the next one sent to phones, it shows
/// the standings with nothing to enter.
class HostLiveScoresBody extends StatelessWidget {
  const HostLiveScoresBody({
    super.key,
    required this.state,
    required this.points,
    required this.onPoints,
    required this.onSave,
    required this.onReveal,
    this.onStopCountdown,
    required this.onRetry,
    this.saving = false,
    this.revealing = false,
  });

  final HostLiveScoresState state;

  /// The points entered for this round so far, by [HostLiveScoreSide.id].
  final Map<String, int> points;
  final void Function(String sideId, int points) onPoints;
  final VoidCallback onSave;
  final VoidCallback onReveal;

  /// Stops a running reveal countdown so the round can be revealed again;
  /// null hides the button.
  final VoidCallback? onStopCountdown;
  final VoidCallback onRetry;
  final bool saving;
  final bool revealing;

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
    final scored = {
      for (final outcome in state.outcomes(points))
        outcome.unitId: outcome.score,
    };
    final preview =
        [
          for (final unit in state.units)
            (unit: unit, total: unit.total + (scored[unit.id] ?? 0)),
        ]..sort((a, b) {
          final byTotal = b.total.compareTo(a.total);
          return byTotal != 0 ? byTotal : a.unit.label.compareTo(b.unit.label);
        });
    if (state.units.isEmpty) {
      return CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.section,
          children: [
            CatchEmptyState(
              icon: CatchIcons.people,
              title: state.courtSides == null
                  ? l10n.hostLiveScoresTitle
                  : l10n.hostFormatsCourtsEmptyTitle,
              message: state.courtSides == null
                  ? l10n.hostLiveScoresNone
                  : l10n.hostFormatsCourtsEmptyBody,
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
                    : l10n.hostLiveScoresAfter(round: state.roundIndex),
                variant: CatchTextVariant.displayTitle,
              ),
            ],
          ),
          if (entering)
            CatchSection(
              children: [
                for (final side in sides)
                  CatchIndexRow(
                    key: ValueKey<String>('host-live-scores-${side.id}'),
                    title: side.label,
                    subtitle: switch ((side.courtIndex, side.total)) {
                      (final court?, _) => l10n.hostFormatsCourt(
                        number: court + 1,
                      ),
                      (_, final total?) => l10n.hostLiveScoresSoFar(
                        total: numbers.format(total),
                      ),
                      _ => null,
                    },
                    onTap: null,
                    density: CatchIndexRowSize.compact,
                    end: CatchRowEnd.control(
                      CatchStepper(
                        value: points[side.id] ?? 0,
                        min: 0,
                        max: maxPoints,
                        enabled: !busy,
                        decreaseSemanticLabel: l10n.hostLiveScoresFewer(
                          team: side.label,
                        ),
                        increaseSemanticLabel: l10n.hostLiveScoresMore(
                          team: side.label,
                        ),
                        onChanged: (value) => onPoints(side.id, value.toInt()),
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
                  ),
              ],
            ),
          if (entering)
            CatchSurface(
              child: CatchStack(
                children: [
                  CatchText(
                    l10n.hostLiveScoresPreview,
                    variant: CatchTextVariant.titleRow,
                  ),
                  CatchSection(
                    children: [
                      for (final (index, row)
                          in preview.take(previewPlaces).indexed)
                        LiveScoreRow(
                          key: ValueKey<String>(
                            'host-live-scores-preview-${row.unit.id}',
                          ),
                          entry: EventSuccessStandingEntry(
                            unitId: row.unit.id,
                            unitLabel: row.unit.label,
                            position: index + 1,
                            value: row.total,
                            roundsRecorded: round,
                          ),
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
            state.countdownSeconds > 0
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
