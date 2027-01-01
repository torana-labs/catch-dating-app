import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/widgets/live_standings_table.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Entering a round: the round as a title, then what the event records. That
/// is points for each team or side on court, a place for each, or a switch
/// for who finished. Points and places also show the standings if the host
/// saves now (hidden from guests), Save and Reveal to everyone, and what the
/// reveal does on guests' phones. On courts, between a scored round and the
/// next one sent to phones, it shows the standings with nothing to enter.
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
    this.stopping = false,
    this.saveError,
    this.revealError,
    this.stopError,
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
  final bool stopping;

  /// Why the last save, reveal or stop did not go through. Each stays over its
  /// button.
  final Object? saveError;
  final Object? revealError;
  final Object? stopError;

  /// The most points a team takes in one round.
  static const int maxPoints = 99;

  /// The preview shows the top three.
  static const int previewPlaces = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostLiveScoresState>(
      data: switch (state.status) {
        HostLiveScoresStatus.loading => const CatchData.loading(),
        HostLiveScoresStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostLiveErrorTitle,
            message: l10n.hostLiveErrorBody,
            retryLabel: l10n.hostLiveRetry,
            onRetry: onRetry,
          ),
        ),
        HostLiveScoresStatus.ready when state.units.isEmpty => CatchData.empty(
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
        ),
        HostLiveScoresStatus.ready => CatchData.ready(state),
      },
      sample: HostLiveScoresState.sample,
      sectionsBuilder: (state) => [
        CatchText(
          state.sides.isNotEmpty
              ? l10n.hostLiveScoresEnter(round: state.roundIndex + 1)
              : state.outcome == EventSuccessUnitOutcome.score
              ? l10n.hostLiveScoresAfter(round: state.roundIndex)
              : l10n.hostLiveResultsAfter(round: state.roundIndex),
          variant: CatchTextVariant.displayTitle,
        ),
        if (state.sides.isNotEmpty)
          // What is being saved waits for its answer.
          AbsorbPointer(
            absorbing: saving || revealing || stopping,
            child: HostLiveScoreEntrySection(
              state: state,
              entered: entered,
              onEnter: onEnter,
            ),
          )
        else
          CatchSection(
            children: [
              LiveStandingsTable(
                entries: state.standings,
                total: state.outcome != EventSuccessUnitOutcome.rank,
              ),
            ],
          ),
      ],
      // Beside the scores on a tablet, under them on a phone.
      asideBuilder: (state) => [
        if (state.sides.isNotEmpty &&
            state.outcome != EventSuccessUnitOutcome.completion)
          CatchSection(
            title: state.preview(entered).length > previewPlaces
                ? l10n.hostLiveScoresPreviewTop(places: previewPlaces)
                : l10n.hostLiveScoresPreview,
            footer: CatchText(
              l10n.hostLiveScoresPrivate,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
            children: [
              LiveStandingsTable(
                entries: state.preview(entered).take(previewPlaces).toList(),
                total: state.outcome != EventSuccessUnitOutcome.rank,
              ),
            ],
          ),
        HostLiveScoreActionsSection(
          state: state,
          saving: saving,
          revealing: revealing,
          stopping: stopping,
          saveError: saveError,
          revealError: revealError,
          stopError: stopError,
          onSave: onSave,
          onReveal: onReveal,
          onStopCountdown: onStopCountdown,
        ),
      ],
    );
  }
}

/// The teams or players and what the host enters for each this round.
class HostLiveScoreEntrySection extends StatelessWidget {
  const HostLiveScoreEntrySection({
    super.key,
    required this.state,
    required this.entered,
    required this.onEnter,
  });

  final HostLiveScoresState state;
  final Map<String, int> entered;

  final void Function(String sideId, int value) onEnter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final sides = state.sides;
    final places = state.outcome == EventSuccessUnitOutcome.rank;
    final finishes = state.outcome == EventSuccessUnitOutcome.completion;
    String? court(HostLiveScoreSide side) => switch (side.courtIndex) {
      final court? => l10n.hostFormatsCourt(number: court + 1),
      null => null,
    };
    return CatchSection(
      title: places
          ? l10n.hostLivePlacesTitle
          : finishes
          ? l10n.hostLiveFinishersTitle
          : null,
      children: [
        for (final side in sides)
          if (finishes)
            CatchSettingRow(
              key: ValueKey<String>('host-live-scores-${side.id}'),
              title: side.label,
              support: court(side),
              value: state.valueFor(entered, side.id) == 1,
              contractExemption: 'Saved with its round, not as a field.',
              onChanged: (done) => onEnter(side.id, done ? 1 : 0),
            )
          else
            CatchIndexRow(
              key: ValueKey<String>('host-live-scores-${side.id}'),
              title: side.label,
              titleMaxLines: 3,
              subtitle:
                  court(side) ??
                  switch (side.total) {
                    final total? when !places => l10n.hostLiveScoresSoFar(
                      total: numbers.format(total),
                    ),
                    _ => null,
                  },
              onTap: null,
              density: CatchIndexRowSize.compact,
              end: CatchRowEnd.control(
                CatchStepper(
                  value: state.valueFor(entered, side.id),
                  min: places ? 1 : 0,
                  max: places ? sides.length : HostLiveScoresBody.maxPoints,
                  decreaseSemanticLabel: places
                      ? l10n.hostLivePlacesHigher(team: side.label)
                      : l10n.hostLiveScoresFewer(team: side.label),
                  increaseSemanticLabel: places
                      ? l10n.hostLivePlacesLower(team: side.label)
                      : l10n.hostLiveScoresMore(team: side.label),
                  onChanged: (value) => onEnter(side.id, value.toInt()),
                ),
              ),
            ),
      ],
    );
  }
}

/// Save first, then Reveal: the one that comes next is filled.
class HostLiveScoreActionsSection extends StatelessWidget {
  const HostLiveScoreActionsSection({
    super.key,
    required this.state,
    required this.saving,
    required this.revealing,
    required this.stopping,
    required this.onSave,
    required this.onReveal,
    this.onStopCountdown,
    this.saveError,
    this.revealError,
    this.stopError,
  });

  final HostLiveScoresState state;
  final bool saving;
  final bool revealing;
  final bool stopping;
  final VoidCallback onSave;
  final VoidCallback onReveal;
  final VoidCallback? onStopCountdown;

  /// What did not go through, over the button that failed.
  final Object? saveError;
  final Object? revealError;
  final Object? stopError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entering = state.sides.isNotEmpty;
    final places = state.outcome == EventSuccessUnitOutcome.rank;
    // Who finished stays with the host team, so there is nothing to reveal.
    final finishes = state.outcome == EventSuccessUnitOutcome.completion;
    return AbsorbPointer(
      absorbing: saving || revealing || stopping,
      child: CatchStack(
        gap: CatchStackGap.g8,
        children: [
          if (saveError case final error? when entering)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          if (entering)
            CatchButton(
              label: l10n.hostLiveScoresSave(round: state.roundIndex + 1),
              fullWidth: true,
              status: saving
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: onSave,
            ),
          if (revealError case final error? when !finishes)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          if (!finishes)
            CatchButton(
              label: state.countingDown
                  ? l10n.hostLiveScoresCountingDown
                  : l10n.hostLiveScoresReveal,
              variant: entering
                  ? CatchButtonVariant.secondary
                  : CatchButtonVariant.primary,
              fullWidth: true,
              status: revealing
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: state.revealRoundIndex == null || state.countingDown
                  ? null
                  : onReveal,
            ),
          if (stopError case final error? when state.countingDown)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          if (state.countingDown && onStopCountdown != null)
            CatchButton(
              key: const ValueKey<String>('host-live-scores-stop'),
              label: l10n.hostLiveScoresStopCountdown,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              status: stopping
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: onStopCountdown,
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
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
