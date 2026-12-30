import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The room on a tablet: who is seated, who is still on the way, who
/// arrived late without a place, and each team or table with its places
/// taken, in two columns.
class HostLiveRoomBody extends StatelessWidget {
  const HostLiveRoomBody({
    super.key,
    required this.state,
    this.seatMap,
    this.checking = false,
    this.error,
    required this.onRetry,
  });

  final HostLiveState state;

  /// The seat map has not answered yet.
  final bool checking;

  /// The seat map could not be read.
  final Object? error;

  /// Starts the seating and the seat map again after either failed.
  final VoidCallback onRetry;

  /// The room's seat map with seat moves, when the night has a saved
  /// layout; it follows the tables.
  final Widget? seatMap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final seated = state.units.fold<int>(0, (sum, unit) => sum + unit.seated);
    final coming = state.booked - state.checkedIn;
    final waiting = state.needs.whereType<HostLiveArrivalNeed>().length;
    final failed = error != null || state.teamsError != null;
    final loading = checking || state.teamsChecking;
    // The tables that are known stay; the map's own trouble follows them.
    final known = state.units.isNotEmpty;
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            minShare: 96,
            children: [
              CatchMetricTile.stat(
                label: l10n.hostLiveRoomSeated,
                // A count that is not known yet is not zero.
                value: !known && (state.teamsChecking || failed)
                    ? '–'
                    : numbers.format(seated),
              ),
              CatchMetricTile.stat(
                label: l10n.hostLiveRoomComing,
                value: numbers.format(coming < 0 ? 0 : coming),
              ),
              CatchMetricTile.stat(
                label: l10n.hostLiveRoomWaiting,
                value: state.needsChecking || state.needsError != null
                    ? '–'
                    : numbers.format(waiting),
              ),
            ],
          ),
          if (known || (!failed && !loading))
            CatchSection(
              title: l10n.hostLiveRoomTitle,
              columns: 2,
              whenEmpty: CatchEmptyReason.fillsItself(
                title: l10n.emptyLiveTeamsAndTablesTitle,
              ),
              children: [
                for (final unit in state.units)
                  CatchIndexRow(
                    key: ValueKey<String>('host-live-room-${unit.label}'),
                    title: unit.label,
                    onTap: null,
                    density: CatchIndexRowSize.compact,
                    end: CatchRowEnd.value(switch (unit.size) {
                      final size? => l10n.hostLiveRoomPlaces(
                        seated: unit.seated,
                        size: size,
                      ),
                      null => numbers.format(unit.seated),
                    }),
                  ),
              ],
            ),
          if (failed)
            CatchSection.failed(
              key: const ValueKey<String>('host-live-room-map-error'),
              title: known ? null : l10n.hostLiveRoomTitle,
              message: l10n.loadFailedTheSeatMap,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            )
          else if (loading)
            CatchSection.loading(title: known ? null : l10n.hostLiveRoomTitle),
          ?seatMap,
        ],
      ),
    );
  }
}
