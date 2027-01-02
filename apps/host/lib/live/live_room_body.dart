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
    this.placedOnMap,
  });

  final HostLiveState state;

  /// The room's seat map with seat moves, when the night has a saved
  /// layout; it follows the tables.
  final Widget? seatMap;

  /// How many guests [seatMap] shows at a table. It names each table and who
  /// sits there, so the plain list stands only without it.
  final int? placedOnMap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final seated =
        placedOnMap ??
        state.units.fold<int>(0, (sum, unit) => sum + unit.seated);
    final coming = state.booked - state.checkedIn;
    final waiting = state.needs.whereType<HostLiveArrivalNeed>().length;
    return CatchPageBody.sections([
      CatchMetricSection(
        children: [
          CatchMetricTile.stat(
            label: l10n.hostLiveRoomSeated,
            value: numbers.format(seated),
          ),
          CatchMetricTile.stat(
            label: l10n.hostLiveRoomComing,
            value: numbers.format(coming < 0 ? 0 : coming),
          ),
          CatchMetricTile.stat(
            label: l10n.hostLiveRoomWaiting,
            value: numbers.format(waiting),
          ),
        ],
      ),
      if (placedOnMap == null)
        CatchSection(
          title: l10n.hostLiveRoomTitle,
          columns: 2,
          empty: l10n.hostLiveRoomEmpty,
          children: [
            for (final unit in state.units)
              CatchFactRow(
                key: ValueKey<String>('host-live-room-${unit.label}'),
                label: unit.label,
                value: switch (unit.size) {
                  final size? => l10n.hostLiveRoomPlaces(
                    seated: unit.seated,
                    size: size,
                  ),
                  null => numbers.format(unit.seated),
                },
              ),
          ],
        ),
      ?seatMap,
    ]);
  }
}
