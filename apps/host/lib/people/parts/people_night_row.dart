import 'package:catch_audience/domain/crm/host_customer_revenue.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One of a person's events with the organizer: the event,
/// what happened (booked, came, canceled or missed) and the day.
class PeopleNightRow extends StatelessWidget {
  const PeopleNightRow({super.key, required this.night, required this.now});

  final HostAudienceEventFact night;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final start = night.eventStartAt;
    return CatchEventRow(
      title: night.displayName,
      date: start == null
          ? CatchIndexRowDate.none(CatchIcons.event)
          : CatchIndexRowDate(
              day: AppTimeFormatters.shortMonth(start),
              date: '${start.day}',
            ),
      support: [
        peopleNightOutcome(context.l10n, night),
        if (start != null && start.year != now.year) '${start.year}',
      ].join(' · '),
      onTap: null,
    );
  }
}

/// What happened at the event, from the attendance record.
String peopleNightOutcome(AppLocalizations l10n, HostAudienceEventFact night) {
  if (night.checkedIn) return l10n.hostPeopleNightCame;
  final status = night.status.toLowerCase();
  if (status.contains('cancel')) return l10n.hostPeopleNightCancelled;
  if (status.contains('noshow') || status.contains('no_show')) {
    return l10n.hostPeopleNightMissed;
  }
  if (status.contains('attend')) return l10n.hostPeopleNightCame;
  return l10n.hostPeopleNightBooked;
}
