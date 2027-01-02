import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One call the team logged with a person: how it went, when, and what was
/// noted.
class PeopleCallRow extends StatelessWidget {
  const PeopleCallRow({super.key, required this.call, required this.now});

  final HostCustomerOutreach call;
  final DateTime now;

  @override
  Widget build(BuildContext context) => CatchFactRow(
    label: hostPersonCallOutcome(context.l10n, call.outcome),
    value: [peopleHistoryDate(call.occurredAt, now), ?call.note].join('\n'),
  );
}

/// The day a thing happened, with its year once that is not [now]'s: a
/// person's history can go back years.
String peopleHistoryDate(DateTime at, DateTime now) => at.year == now.year
    ? AppTimeFormatters.weekdayDayMonth(at)
    : AppTimeFormatters.monthDayYear(at);

/// How a call went, in the words the call sheet offers.
String hostPersonCallOutcome(
  AppLocalizations l10n,
  HostCustomerOutreachOutcome outcome,
) => switch (outcome) {
  HostCustomerOutreachOutcome.reached => l10n.hostPeopleCallReached,
  HostCustomerOutreachOutcome.noAnswer => l10n.hostPeopleCallNoAnswer,
  HostCustomerOutreachOutcome.leftMessage => l10n.hostPeopleCallLeftMessage,
  HostCustomerOutreachOutcome.wrongContact => l10n.hostPeopleCallWrongNumber,
  HostCustomerOutreachOutcome.attempted => l10n.hostPeopleCallAttempted,
};
