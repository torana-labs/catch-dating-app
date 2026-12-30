import 'package:catch_host_app/live/formats/formats_clock.dart';
import 'package:catch_host_app/live/formats/formats_pods_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_court_row.dart';
import 'package:catch_live/parts/formats_person_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Pace pods in board order: what pods are made from, the counts, a tile
/// per pod with its pace and runners, the runners who need a pod (each
/// with the pod to put them in), and the grouping rules.
///
/// Not drawn, because nothing backs them: Send pods to runners and Shuffle
/// (a runner sees their pod as soon as they are placed, and nothing
/// re-forms pods), a pod leader, and "Spread first-timers across pods".
class HostFormatsPodsBody extends StatelessWidget {
  const HostFormatsPodsBody({
    super.key,
    required this.state,
    required this.onPlace,
    required this.onRules,
    required this.onAddPods,
    required this.onRetry,
    this.placing = const <String>{},
  });

  final HostFormatsPodsState state;

  /// Puts a runner in a pod.
  final void Function(HostFormatsUnplaced runner, HostFormatsPod pod) onPlace;
  final VoidCallback onRules;

  /// Opens the event to add pace groups, when its route has none.
  final VoidCallback onAddPods;
  final VoidCallback onRetry;

  /// Runners whose move is on its way, by attendee.
  final Set<String> placing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostFormatsPodsStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.cards),
        );
      case HostFormatsPodsStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error ?? StateError('The pods could not be read.'),
            title: l10n.loadFailedThePods,
            context: AppErrorContext.event,
            onRetry: onRetry,
          ),
        );
      case HostFormatsPodsStatus.noPods:
        return CatchPageBody.screen(
          child: CatchEmptyState.because(
            CatchEmptyReason.firstUse(
              title: l10n.emptyPodsTitle,
              message: l10n.hostFormatsPodsNoneBody,
              action: CatchEmptyAction(
                label: l10n.emptyPodsAction,
                onPressed: onAddPods,
              ),
            ),
            icon: CatchIcons.people,
          ),
        );
      case HostFormatsPodsStatus.ready:
        break;
    }
    final target = state.smallest;
    return CatchPageBody.screen(
      children: [
        CatchText(l10n.hostFormatsPodsIntro),
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          minShare: 96,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostFormatsStatRunners,
              value: '${state.runners}',
            ),
            CatchMetricTile.stat(
              label: l10n.hostFormatsStatPods,
              value: '${state.pods.length}',
            ),
            CatchMetricTile.stat(
              label: l10n.hostFormatsStatNoPod,
              // A count that is not known yet is not zero.
              value: state.checking || state.podsError != null
                  ? '–'
                  : '${state.unplaced.length}',
            ),
          ],
        ),
        for (final pod in state.pods)
          CatchSurface(
            key: ValueKey<String>('formats-pod-${pod.id}'),
            child: CatchStack(
              children: [
                CatchStack(
                  direction: CatchStackDirection.row,
                  justify: CatchStackJustify.between,
                  align: CatchStackAlign.start,
                  children: [
                    Expanded(
                      child: CatchStack(
                        gap: CatchStackGap.g2,
                        children: [
                          CatchText(
                            pod.label,
                            variant: CatchTextVariant.titleBar,
                          ),
                          if (pod.paceSecondsPerKm case final pace?)
                            CatchText(
                              l10n.hostFormatsPodPace(
                                pace: formatsClockSeconds(pace),
                              ),
                              variant: CatchTextVariant.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    if (pod.runners.isNotEmpty ||
                        (!state.checking && state.podsError == null))
                      CatchBadge(
                        label: l10n.hostFormatsRunnersCount(
                          count: pod.runners.length,
                        ),
                      ),
                  ],
                ),
                if (pod.runners.isNotEmpty)
                  FormatsPlayersRow(players: pod.runners)
                // Needs a pod, below, has the retry for every runner.
                else if (state.podsError != null)
                  CatchText(
                    l10n.loadFailedRunners,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  )
                else if (state.checking)
                  const CatchSkeleton.content(
                    child: FormatsPlayersRow(
                      players: [CatchSkeleton.samplePersonName],
                    ),
                  )
                else
                  CatchSection(
                    whenEmpty: CatchEmptyReason.fillsItself(
                      title: l10n.hostFormatsPodEmpty,
                    ),
                    children: const [],
                  ),
              ],
            ),
          ),
        if (state.unplaced.isEmpty && state.podsError != null)
          CatchSection.failed(
            key: const ValueKey<String>('formats-pods-error'),
            title: l10n.hostFormatsNeedsPod,
            message: l10n.loadFailedRunners,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          )
        else if (state.unplaced.isEmpty && state.checking)
          CatchSection.loading(title: l10n.hostFormatsNeedsPod)
        else
          CatchSection(
            title: l10n.hostFormatsNeedsPod,
            note: state.checking && state.podsError == null
                ? l10n.hostFormatsChecking
                : null,
            whenEmpty: CatchEmptyReason.allClear(
              title: l10n.emptyPodsNeedsAPodTitle,
            ),
            children: [
              if (state.podsError != null)
                CatchIndexRow(
                  key: const ValueKey<String>('formats-pods-error'),
                  title: l10n.loadFailedRunners,
                  titleMaxLines: 3,
                  density: CatchIndexRowSize.roomy,
                  onTap: null,
                  end: CatchRowEnd.action(
                    label: l10n.sharedActionTryAgain,
                    onPressed: onRetry,
                  ),
                ),
              for (final runner in state.unplaced)
                FormatsPersonRow(
                  key: ValueKey<String>(
                    'formats-unplaced-${runner.attendeeId}',
                  ),
                  name: runner.name,
                  subtitle: !runner.movable
                      ? l10n.hostFormatsCannotMove
                      : l10n.hostFormatsNoPaceYet,
                  density: CatchIndexRowSize.roomy,
                  end: target == null || !runner.movable
                      ? const CatchRowEnd.none()
                      : CatchRowEnd.action(
                          label: target.label,
                          onPressed: placing.contains(runner.attendeeId)
                              ? null
                              : () => onPlace(runner, target),
                        ),
                ),
            ],
          ),
        CatchSection(
          title: l10n.hostFormatsRules,
          action: CatchSectionAction.opens(
            label: l10n.hostFormatsAllRules,
            onPressed: onRules,
          ),
          children: [
            CatchIndexRow(
              title: l10n.hostFormatsPodsRulesRow,
              subtitle: l10n.hostFormatsUseAnswersNote,
              icon: CatchIcons.forms,
              onTap: onRules,
              density: CatchIndexRowSize.roomy,
              end: const CatchRowEnd.opens(),
            ),
          ],
        ),
      ],
    );
  }
}
