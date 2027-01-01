import 'package:catch_host_app/live/formats/formats_crawl_state.dart';
import 'package:catch_host_app/live/matches/matches_body.dart'
    show matchesTimelineCopy;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/live_plan_step_status.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The crawl board in board order: the stop the group is at in the
/// nights-out colour, with its clock, who is with the crawl and Move
/// everyone; the route as a timeline; the arrival groups; who has not
/// joined yet, each with Message; and the return sweep, when [onSweep] is
/// given.
class HostFormatsCrawlBody extends StatelessWidget {
  const HostFormatsCrawlBody({
    super.key,
    required this.state,
    required this.now,
    required this.onMove,
    required this.onMessage,
    required this.onRetry,
    this.onSweep,
    this.onGuests,
    this.onTools,
  });

  final HostFormatsCrawlState state;

  /// The clock the stop the group is at reads from.
  final DateTime now;
  final VoidCallback onMove;
  final VoidCallback onMessage;
  final VoidCallback onRetry;

  /// Opens the return sweep; null hides it.
  final VoidCallback? onSweep;

  /// Opens the door, where a late guest is checked in; null hides Guests.
  final VoidCallback? onGuests;

  /// Opens night tools: settings, departures, pace groups and the full
  /// help and delivery queues; null hides it.
  final VoidCallback? onTools;

  /// Not here yet shows this many people; the note counts the rest.
  static const int missingShown = 5;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormatsCrawlState>(
      data: switch (state.status) {
        HostFormatsCrawlStatus.loading => const CatchData.loading(),
        HostFormatsCrawlStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostFormatsErrorTitle,
            message: l10n.hostFormatsErrorBody,
            retryLabel: l10n.hostFormatsRetry,
            onRetry: onRetry,
          ),
        ),
        HostFormatsCrawlStatus.noRoute => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.route,
            title: l10n.hostFormatsCrawlNoRouteTitle,
            message: l10n.hostFormatsCrawlNoRouteBody,
          ),
        ),
        HostFormatsCrawlStatus.running => CatchData.ready(state),
      },
      sample: HostFormatsCrawlState.sample,
      sectionsBuilder: (state) {
        final current = state.currentIndex(now);
        final stop = current < 0 ? null : state.stops[current];
        final next = state.nextStop(now);
        return [
          CatchSurface(
            block: CatchSurfaceBlock.spotlight,
            color: CatchSurfaceColor.nightsOut,
            child: CatchStack(
              children: [
                CatchStack(
                  direction: CatchStackDirection.row,
                  justify: CatchStackJustify.between,
                  children: [
                    Flexible(
                      child: CatchText(
                        stop == null
                            ? l10n.hostFormatsCrawlBefore(
                                total: state.stops.length,
                              )
                            : l10n.hostFormatsCrawlKicker(
                                number: current + 1,
                                total: state.stops.length,
                                time: AppTimeFormatters.time(stop.startsAt),
                              ),
                        variant: CatchTextVariant.labelKicker,
                        maxLines: 1,
                      ),
                    ),
                    if (next != null)
                      CatchText(
                        l10n.hostFormatsCrawlLeave(
                          time: AppTimeFormatters.time(next.startsAt),
                        ),
                        variant: CatchTextVariant.labelKicker,
                        numeric: true,
                      ),
                  ],
                ),
                CatchText(
                  (stop ?? state.stops.first).stop.title,
                  variant: CatchTextVariant.displayLg,
                ),
                CatchMeter(
                  value: state.booked == 0 ? 0 : state.here.toDouble(),
                  max: state.booked == 0 ? 1 : state.booked.toDouble(),
                  label: l10n.hostFormatsCrawlWithUs(
                    here: state.here,
                    total: state.booked,
                  ),
                  showLabel: true,
                ),
                if (next != null)
                  CatchButton(
                    key: const ValueKey<String>('formats-crawl-move'),
                    label: l10n.hostFormatsCrawlMove(stop: next.stop.title),
                    fullWidth: true,
                    onPressed: onMove,
                  ),
              ],
            ),
          ),
          CatchSection(
            title: l10n.hostFormatsCrawlRoute,
            children: [
              CatchTimelineList(
                copy: matchesTimelineCopy(l10n),
                steps: [
                  for (final (index, item) in state.stops.indexed)
                    CatchSectionStep(
                      title: item.stop.title,
                      time: AppTimeFormatters.clock(item.startsAt),
                      subtitle: item.place,
                      status: switch (state.stopStatus(index, now)) {
                        LivePlanStepStatus.done => CatchSectionStepStatus.done,
                        LivePlanStepStatus.now =>
                          CatchSectionStepStatus.current,
                        LivePlanStepStatus.next => CatchSectionStepStatus.next,
                      },
                    ),
                ],
              ),
            ],
          ),
          if (state.groups.isNotEmpty)
            CatchSection(
              title: l10n.hostFormatsCrawlGroups,
              children: [
                for (final group in state.groups)
                  CatchFactRow(
                    key: ValueKey<String>('formats-group-${group.label}'),
                    label: group.label,
                    value: l10n.hostFormatsCrawlGroupHere(
                      here: group.here,
                      total: group.total,
                    ),
                  ),
              ],
            ),
          CatchSection(
            title: l10n.hostFormatsCrawlNotHere,
            note: state.missing.length > missingShown
                ? l10n.hostFormatsCrawlNotHereMore(
                    count: state.missing.length - missingShown,
                  )
                : null,
            empty: l10n.hostFormatsCrawlEveryoneHere,
            children: [
              for (final person in state.missing.take(missingShown))
                CatchPersonRow(
                  key: ValueKey<String>('formats-missing-${person.name}'),
                  name: person.name,
                  support: person.group,
                  action: CatchRowEndAction(
                    label: l10n.hostFormatsMessage,
                    onPressed: onMessage,
                  ),
                ),
            ],
          ),
          CatchSection(
            children: [
              if (onTools case final onTools?)
                CatchLinkRow(
                  key: const ValueKey<String>('formats-crawl-tools'),
                  title: l10n.hostLiveTools,
                  icon: CatchIcons.settings,
                  onTap: onTools,
                ),
              if (onGuests case final onGuests?)
                CatchLinkRow(
                  key: const ValueKey<String>('formats-crawl-guests'),
                  title: l10n.hostLiveViewGuests,
                  icon: CatchIcons.people,
                  onTap: onGuests,
                ),
              if (onSweep case final onSweep?)
                CatchLinkRow(
                  key: const ValueKey<String>('formats-crawl-sweep'),
                  title: l10n.hostFormatsCrawlSweep,
                  icon: CatchIcons.flag,
                  onTap: onSweep,
                ),
            ],
          ),
        ];
      },
    );
  }
}
