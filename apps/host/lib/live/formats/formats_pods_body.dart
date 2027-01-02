import 'package:catch_host_app/live/formats/formats_clock.dart';
import 'package:catch_host_app/live/formats/formats_pods_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_court_row.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    required this.onRetry,
    this.placing = const <String>{},
    this.placeErrors = const <String, Object>{},
  });

  final HostFormatsPodsState state;

  /// Puts a runner in a pod.
  final void Function(HostFormatsUnplaced runner, HostFormatsPod pod) onPlace;
  final VoidCallback onRules;
  final VoidCallback onRetry;

  /// Runners whose move is on its way, by attendee.
  final Set<String> placing;

  /// Why a runner found no pod, by attendee.
  final Map<String, Object> placeErrors;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormatsPodsState>(
      data: switch (state.status) {
        HostFormatsPodsStatus.loading => const CatchData.loading(),
        HostFormatsPodsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostFormatsPodsFailed,
            message: l10n.hostFormatsErrorBody,
            retryLabel: l10n.hostFormatsRetry,
            onRetry: onRetry,
          ),
        ),
        HostFormatsPodsStatus.noPods => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.route,
            title: l10n.hostFormatsPodsNoneTitle,
            message: l10n.hostFormatsPodsNoneBody,
          ),
        ),
        HostFormatsPodsStatus.ready => CatchData.ready(state),
      },
      sample: HostFormatsPodsState.sample,
      lane: CatchPageBodySize.reading,
      sectionsBuilder: (state) {
        final target = state.smallest;
        return [
          CatchText(l10n.hostFormatsPodsIntro),
          // The only thing to do here comes first.
          CatchSection(
            title: l10n.hostFormatsNeedsPod,
            note: state.checking && state.podsError == null
                ? l10n.hostFormatsChecking
                : target != null &&
                      state.unplaced.any((runner) => runner.movable)
                ? l10n.hostFormatsNeedsPodNote(pod: target.label)
                : null,
            empty: state.checking ? null : l10n.hostFormatsNeedsPodNone,
            children: [
              if (state.podsError case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  key: const ValueKey<String>('formats-pods-error'),
                  title: l10n.hostFormatsPodsFailed,
                  onRetry: onRetry,
                ),
              for (final runner in state.unplaced) ...[
                if (placeErrors[runner.attendeeId] case final error?)
                  CatchLocalizedErrorBanner(error),
                CatchPersonRow(
                  key: ValueKey<String>(
                    'formats-unplaced-${runner.attendeeId}',
                  ),
                  name: runner.name,
                  support: runner.movable ? null : l10n.hostFormatsCannotMove,
                  action: target == null || !runner.movable
                      ? null
                      : CatchRowEndAction(
                          label: l10n.hostFormatsAdd,
                          semanticLabel: l10n.hostFormatsNeedsPodAdd(
                            name: runner.name,
                            pod: target.label,
                          ),
                          busy: placing.contains(runner.attendeeId),
                          onPressed: () => onPlace(runner, target),
                        ),
                ),
              ],
            ],
          ),
          CatchSection(
            title: l10n.hostFormatsPodsList,
            children: [
              for (final pod in state.pods)
                CatchFactRow(
                  key: ValueKey<String>('formats-pod-${pod.id}'),
                  label: pod.label,
                  value: pod.runners.isEmpty
                      ? l10n.hostFormatsPodEmpty
                      : l10n.hostFormatsRunnersCount(count: pod.runners.length),
                  support: switch ([
                    if (pod.paceSecondsPerKm case final pace?)
                      l10n.hostFormatsPodPace(pace: formatsClockSeconds(pace)),
                    if (pod.runners.isNotEmpty)
                      formatsFirstNames(context, pod.runners),
                  ]) {
                    [] => null,
                    final parts => parts.join(' · '),
                  },
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostFormatsRules,
            children: [
              CatchLinkRow(
                title: l10n.hostFormatsPodsRulesRow,
                support: l10n.hostFormatsUseAnswersNote,
                icon: CatchIcons.forms,
                onTap: onRules,
              ),
            ],
          ),
        ];
      },
    );
  }
}
