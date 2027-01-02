import 'package:catch_host_app/live/formats/formats_clock.dart';
import 'package:catch_host_app/live/formats/formats_courts_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_court_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The court board in board order: the round in the courts color with its
/// clock and Rotate now, On court, Sitting out, Coming up and Fair so far.
/// On a wide window the courts stand two by two and the rest beside them.
///
/// There is no Pause: the plan has no paused state to record (GAP-Z3).
class HostFormatsCourtsBody extends StatelessWidget {
  const HostFormatsCourtsBody({
    super.key,
    required this.state,
    required this.now,
    required this.onRotate,
    required this.onSetUp,
    required this.onRetry,
    this.rotating = false,
    this.onEditRotations,
    this.rotateError,
    this.editError,
    this.editorWaits = false,
  });

  final HostFormatsCourtsState state;

  /// The clock the time left reads from.
  final DateTime now;
  final VoidCallback onRotate;
  final VoidCallback onSetUp;
  final VoidCallback onRetry;

  /// A rotate command is on its way.
  final bool rotating;

  /// Moves players between rounds by hand; null hides Edit rotations.
  final VoidCallback? onEditRotations;

  /// Edit rotations was asked for while a round is being sent.
  final bool editorWaits;

  /// Why the last round was not sent, and why the rotations did not open.
  final Object? rotateError;
  final Object? editError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormatsCourtsState>(
      data: switch (state.status) {
        HostFormatsCourtsStatus.loading => const CatchData.loading(),
        HostFormatsCourtsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostFormatsCourtsFailed,
            message: l10n.hostFormatsErrorBody,
            retryLabel: l10n.hostFormatsRetry,
            onRetry: onRetry,
          ),
        ),
        HostFormatsCourtsStatus.noPlan ||
        HostFormatsCourtsStatus.noRotations => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.rules,
            title: l10n.hostFormatsCourtsEmptyTitle,
            message: l10n.hostFormatsCourtsEmptyBody,
            actions: [
              CatchButton(
                label: l10n.hostFormatsCourtsSetUp,
                variant: CatchButtonVariant.secondary,
                onPressed: onSetUp,
              ),
            ],
          ),
        ),
        HostFormatsCourtsStatus.running => CatchData.ready(state),
      },
      sample: HostFormatsCourtsState.sample,
      sectionsBuilder: (state) => [
        HostFormatsCourtsRoundCard(
          state: state,
          left: state.endsAt?.difference(now),
          rotating: rotating,
          rotateError: rotateError,
          onRotate: onRotate,
        ),
        if (editError case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        CatchSection(
          title: l10n.hostFormatsOnCourt,
          columns: 2,
          action: switch (onEditRotations) {
            final edit? => CatchSectionAction(
              label:
                  l10n.eventSuccessEventSuccessHostOverridesLabelEditRotations,
              busy: editorWaits,
              onPressed: edit,
            ),
            null => null,
          },
          children: [
            for (final court in state.courts)
              FormatsCourtRow(
                key: ValueKey<String>('formats-court-${court.index}'),
                index: court.index,
                players: court.players,
                opponents: court.opponents,
              ),
          ],
        ),
      ],
      asideBuilder: (state) => [
        CatchSection(
          title: l10n.hostFormatsSittingOut,
          note: l10n.hostFormatsSittingOutNote(count: state.sitters.length),
          empty: l10n.hostFormatsSittingOutNone,
          children: [
            for (final sitter in state.sitters)
              CatchPersonRow(
                key: ValueKey<String>('formats-sitter-${sitter.name}'),
                name: sitter.name,
                support: l10n.hostFormatsCourtMinutes(
                  on: sitter.minutesOn,
                  off: sitter.minutesOff,
                ),
                // Most play the next round, so only the rest are marked.
                badge: sitter.next == HostFormatsSitOutNext.outAgain
                    ? CatchIndexRowBadge(
                        label: l10n.hostFormatsOutAgain,
                        tone: CatchBadgeTone.warning,
                      )
                    : null,
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostFormatsComingUp,
          children: [
            CatchFactRow(
              label: l10n.hostFormatsNextRound,
              value: _nextRound(context),
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostFormatsFairSoFar,
          children: [
            CatchFactRow(
              label: l10n.hostFormatsStatNewPartners,
              value: '${state.newPartners}',
            ),
            CatchFactRow(
              label: l10n.hostFormatsStatRepeats,
              value: '${state.repeatPartners}',
            ),
            CatchFactRow(
              label: l10n.hostFormatsStatCourtTimeApart,
              value: l10n.hostFormatsMinutesShort(
                minutes: state.courtTimeApartMinutes,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _nextRound(BuildContext context) {
    final l10n = context.l10n;
    if (state.lastRound) return l10n.hostFormatsNextRoundNone;
    final on = formatsFirstNames(context, state.comingOn);
    final off = formatsFirstNames(context, state.goingOff);
    if (on.isEmpty && off.isEmpty) return l10n.hostFormatsNextRoundSame;
    if (off.isEmpty) return l10n.hostFormatsNextRoundOn(names: on);
    if (on.isEmpty) return l10n.hostFormatsNextRoundOff(names: off);
    return l10n.hostFormatsNextRoundSwap(on: on, off: off);
  }
}

/// The round in the courts color: its clock, how much of it is played, and
/// Rotate now, which sends the next round to every phone, or Start round 1
/// before the first. It is off on the last round and until the next is made.
class HostFormatsCourtsRoundCard extends StatelessWidget {
  const HostFormatsCourtsRoundCard({
    super.key,
    required this.state,
    required this.left,
    required this.rotating,
    required this.onRotate,
    this.rotateError,
  });

  final HostFormatsCourtsState state;

  /// What is left of the round playing now; null before the first.
  final Duration? left;
  final bool rotating;
  final VoidCallback onRotate;

  /// Why the last round was not sent, over the button that sends it.
  final Object? rotateError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final left = this.left;
    final clock = left == null
        ? null
        : left.isNegative
        ? l10n.hostFormatsOver(time: formatsClock(-left))
        : l10n.hostFormatsLeft(time: formatsClock(left));
    final length = state.intervalMinutes * 60;
    final played = left == null || state.roundIndex < 0
        ? 0
        : length <= 0
        ? 1
        : (1 - left.inSeconds / length).clamp(0, 1);
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: CatchSurfaceColor.courts,
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            children: [
              Flexible(
                child: CatchText(
                  state.roundIndex < 0
                      ? l10n.hostFormatsRoundFirst(total: state.rounds)
                      : l10n.hostFormatsRound(
                          number: state.roundIndex + 1,
                          total: state.rounds,
                        ),
                  variant: CatchTextVariant.labelKicker,
                  maxLines: 1,
                ),
              ),
              // The big line under it has the time, but not on the last
              // round.
              if (clock != null && state.lastRound)
                CatchText(
                  clock,
                  variant: CatchTextVariant.labelKicker,
                  numeric: true,
                ),
            ],
          ),
          CatchText(
            state.roundIndex < 0
                ? l10n.hostFormatsFirstRoundReady
                : state.lastRound
                ? l10n.hostFormatsLastRound
                : left != null && left.isNegative
                ? clock!
                : l10n.hostFormatsRotateIn(
                    time: formatsClock(left ?? Duration.zero),
                  ),
            variant: CatchTextVariant.displayLg,
          ),
          CatchMeter(value: played * 100, label: l10n.hostFormatsTimeInGame),
          if (rotateError case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          CatchButton(
            key: const ValueKey<String>('formats-courts-rotate'),
            label: state.roundIndex < 0
                ? l10n.hostFormatsStartFirstRound
                : l10n.hostFormatsRotateNow,
            fullWidth: true,
            status: rotating
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: state.nextReady && !state.lastRound ? onRotate : null,
          ),
        ],
      ),
    );
  }
}
