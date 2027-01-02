import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everyone leaving on one day, in the order they have to leave their hotel,
/// or everyone with no time yet. A tap returns the departure to change; one
/// who has already left stays as it is.
class HostProgramDeparturesDaySheet extends StatelessWidget {
  const HostProgramDeparturesDaySheet({
    super.key,
    required this.day,
    required this.departures,
    required this.hotels,
  });

  /// Null for the departures with no time yet.
  final DateTime? day;
  final List<ProgramDepartureRow> departures;
  final List<ProgramHotel> hotels;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = {for (final hotel in hotels) hotel.hotelId: hotel.name};
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            for (final row in departures)
              CatchPersonRow(
                key: ValueKey<String>('host-program-departure-${row.legId}'),
                name: row.guestDisplayName,
                support: [
                  if (row.leaveBy case final at?)
                    l10n.hostProgramDepartureLeavesAt(
                      time: AppTimeFormatters.time(at),
                    ),
                  ?row.flightNumber,
                  if (row.passengers > 1)
                    l10n.hostProgramPeople(count: row.passengers),
                  ?names[row.hotelId],
                ].join(' · '),
                value: row.state == ProgramDepartureState.left
                    ? l10n.hostProgramDepartureLeft
                    : null,
                onTap: row.state == ProgramDepartureState.left
                    ? null
                    : () => Navigator.of(context).pop(row),
              ),
          ],
        ),
      ],
      key: const ValueKey<String>('host-program-departures-day'),
      title: day == null
          ? l10n.hostProgramTravelNoTimeYet
          : AppTimeFormatters.weekdayDayMonth(day!),
      subtitle: l10n.hostProgramPeople(
        count: departures.fold(0, (sum, row) => sum + row.passengers),
      ),
    );
  }
}
