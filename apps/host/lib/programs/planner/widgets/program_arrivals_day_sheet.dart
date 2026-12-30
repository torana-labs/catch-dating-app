import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everyone arriving on one day, in the order they reach the curb. A tap
/// returns the journey to change.
class HostProgramArrivalsDaySheet extends StatelessWidget {
  const HostProgramArrivalsDaySheet({
    super.key,
    required this.day,
    required this.arrivals,
  });

  final DateTime day;
  final CatchFilled<ArrivalsRosterRow> arrivals;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      key: const ValueKey<String>('host-program-arrivals-day'),
      title: AppTimeFormatters.weekdayDayMonth(day),
      subtitle: l10n.hostProgramPeople(
        count: arrivals.fold(0, (sum, row) => sum + row.passengers),
      ),
      child: CatchSection(
        children: [
          for (final row in arrivals)
            CatchIndexRow(
              key: ValueKey<String>('host-program-arrival-${row.legId}'),
              title: row.guestDisplayName,
              subtitle: [
                AppTimeFormatters.time(row.curbAt!),
                ?row.flightNumber,
                row.destinationLabel,
              ].join(' · '),
              end: const CatchRowEnd.opens(),
              onTap: () => Navigator.of(context).pop(row),
            ),
        ],
      ),
    );
  }
}
