import 'package:catch_audience/domain/crm/host_customer_revenue.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One of a person's events with the organizer: the event,
/// what happened (booked, came, canceled or missed) and the day.
class PeopleNightRow extends StatelessWidget {
  const PeopleNightRow({super.key, required this.night});

  final HostAudienceEventFact night;

  @override
  Widget build(BuildContext context) {
    final start = night.eventStartAt;
    return CatchFactRow(
      label: night.displayName,
      value: [
        peopleNightOutcome(context.l10n, night),
        if (start != null) peopleHistoryDate(start),
      ].join(' · '),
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
