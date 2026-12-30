import 'package:catch_host_app/live/formats/formats_crawl_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/formats_person_row.dart';
import 'package:catch_live/parts/formats_stop_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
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
    required this.onAddStop,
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

  /// Opens the event to add stops, when its route has none.
  final VoidCallback onAddStop;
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
    switch (state.status) {
      case HostFormatsCrawlStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.detail),
        );
      case HostFormatsCrawlStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error ?? StateError('The crawl could not be read.'),
            title: l10n.loadFailedTheCrawl,
            context: AppErrorContext.event,
            onRetry: onRetry,
          ),
        );
      case HostFormatsCrawlStatus.noRoute:
        return CatchPageBody.screen(
          child: CatchEmptyState.because(
            CatchEmptyReason.firstUse(
              title: l10n.emptyCrawlTitle,
              message: l10n.emptyCrawlBody,
              action: CatchEmptyAction(
                label: l10n.emptyCrawlAction,
                onPressed: onAddStop,
              ),
            ),
            icon: CatchIcons.route,
          ),
        );
      case HostFormatsCrawlStatus.running:
        break;
    }
    final current = state.currentIndex(now);
    final stop = current < 0 ? null : state.stops[current];
    final next = state.nextStop(now);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: CatchSurfaceColor.nightsOut,
          child: CatchStack(
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                justify: CatchStackJustify.between,
                gap: CatchStackGap.g8,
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
        if (CatchFilled.of(state.stops) case final stops?)
          CatchSection(
            title: l10n.hostFormatsCrawlRoute,
            timeline: true,
            dividers: CatchSectionPlacement.none,
            children: [
              for (final (index, item) in stops.indexed)
                FormatsStopRow(
                  key: ValueKey<String>('formats-stop-${item.stop.id}'),
                  stop: item.stop,
                  startsAt: item.startsAt,
                  status: state.stopStatus(index, now),
                  format: CatchFormat.nightsOut,
                  address: item.changed ? item.address : null,
                ),
            ],
          ),
        if (CatchFilled.of(state.groups) case final groups?)
          CatchSection(
            title: l10n.hostFormatsCrawlGroups,
            children: [
              for (final group in groups)
                CatchIndexRow(
                  key: ValueKey<String>('formats-group-${group.label}'),
                  title: group.label,
                  icon: CatchIcons.people,
                  onTap: null,
                  density: CatchIndexRowSize.compact,
                  end: CatchRowEnd.value(
                    l10n.hostFormatsCrawlGroupHere(
                      here: group.here,
                      total: group.total,
                    ),
                    tone: group.here >= group.total
                        ? CatchIndexRowTone.success
                        : CatchIndexRowTone.warning,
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
          whenEmpty: CatchEmptyReason.allClear(
            title: state.booked == 0
                ? l10n.emptyEventGuestsTitle
                : l10n.emptyCrawlNotHereYetTitle,
          ),
          children: [
            for (final person in state.missing.take(missingShown))
              FormatsPersonRow(
                key: ValueKey<String>('formats-missing-${person.name}'),
                name: person.name,
                subtitle: person.group,
                end: CatchRowEnd.action(
                  label: l10n.hostFormatsMessage,
                  onPressed: onMessage,
                ),
              ),
          ],
        ),
        if (onTools case final onTools?)
          CatchButton(
            key: const ValueKey<String>('formats-crawl-tools'),
            label: l10n.hostLiveTools,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.settings),
            fullWidth: true,
            onPressed: onTools,
          ),
        if (onGuests case final onGuests?)
          CatchButton(
            key: const ValueKey<String>('formats-crawl-guests'),
            label: l10n.hostLiveViewGuests,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.people),
            fullWidth: true,
            onPressed: onGuests,
          ),
        if (onSweep case final onSweep?)
          CatchButton(
            key: const ValueKey<String>('formats-crawl-sweep'),
            label: l10n.hostFormatsCrawlSweep,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onSweep,
          ),
      ],
    );
  }
}
