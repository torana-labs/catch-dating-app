import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/parts/host_roster_labels.dart';
import 'package:catch_host_app/door/door_body.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/event_guests_body.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../people/people_test_pump.dart';
import '../../support/events/guest_labels_fixtures.dart';

/// The end of the list's heading, when it names [label].
Finder _narrowedTo(String label) => find.widgetWithText(CatchButton, label);

Finder _option(HostRosterInsightFilter label) =>
    find.byKey(ValueKey<Object?>(label));

Future<void> _open(WidgetTester tester, String narrowedTo) async {
  await tester.ensureVisible(_narrowedTo(narrowedTo));
  await tester.tap(_narrowedTo(narrowedTo));
  await pumpFeatureUi(tester);
}

Future<void> _choose(
  WidgetTester tester,
  HostRosterInsightFilter label, {
  String from = 'Everyone',
}) async {
  await _open(tester, from);
  await tester.tap(_option(label));
  await pumpFeatureUi(tester);
}

Finder _in(String key, String text) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.textContaining(text),
);

/// The guest list with the label choice held as the section holds it.
class _Guests extends StatefulWidget {
  const _Guests({required this.state, required this.list, this.onRetry});

  final HostEventGuestsState state;
  final HostEventGuestList list;
  final VoidCallback? onRetry;

  @override
  State<_Guests> createState() => _GuestsState();
}

class _GuestsState extends State<_Guests> {
  var _label = HostRosterInsightFilter.all;

  @override
  Widget build(BuildContext context) => HostEventGuestsBody(
    state: widget.state,
    list: widget.list,
    label: _label,
    onLabel: (label) => setState(() => _label = label),
    onList: (_) {},
    onLetIn: (_) {},
    onOffer: (_) {},
    onOfferAll: () {},
    onRetry: widget.onRetry ?? () {},
  );
}

DoorBody _door(
  DoorState state, {
  ValueChanged<HostRosterInsightFilter>? onLabel,
}) => DoorBody(
  state: state,
  onFilter: (_) {},
  onSearch: (_) {},
  onLabel: onLabel,
  onGuestAction: (_) {},
  onScan: () {},
  onRetrySync: () {},
  onDiscardRefused: () {},
);

void main() {
  test('a row shows its three most telling labels, in order', () {
    final insight = labelled('a', Label.values.toSet());
    expect(hostRosterRowLabels(insight, from: hostGuestListLabels), [
      Label.member,
      Label.highImpactAdvocate,
      Label.topCatchSpender,
    ]);
    expect(hostRosterRowLabels(null, from: hostGuestListLabels), isEmpty);
  });

  test('until a guest’s history is worked out, only membership shows', () {
    final pending = labelled('a', {
      Label.member,
      Label.regular,
    }, availability: HostRosterInsightAvailability.projectionPending);
    expect(hostRosterRowLabels(pending, from: hostGuestListLabels), [
      Label.member,
    ]);
  });

  test('labels say whether they are complete, on their way or unread', () {
    HostEventRosterInsights read(HostRosterInsightCoverage coverage) =>
        HostEventRosterInsights(
          eventId: 'e',
          organizerId: 'o',
          cutoffAt: null,
          sourceCoverage: coverage,
          spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
          rows: const [],
          computedAt: null,
        );
    HostEventGuestLabels of(HostEventRosterInsights? insights, bool failed) =>
        HostEventGuestLabels.of(insights, failed: failed);
    expect(
      of(read(HostRosterInsightCoverage.exact), false),
      HostEventGuestLabels.ready,
    );
    expect(
      of(read(HostRosterInsightCoverage.partial), false),
      HostEventGuestLabels.preparing,
    );
    expect(
      of(const HostEventRosterInsights.missing('e'), false),
      HostEventGuestLabels.preparing,
    );
    expect(
      of(read(HostRosterInsightCoverage.invalidSource), false),
      HostEventGuestLabels.unavailable,
    );
    expect(of(null, true), HostEventGuestLabels.unavailable);
    // Still loading: the guests are there, so nothing is said.
    expect(of(null, false), HostEventGuestLabels.ready);
  });

  testWidgets('the guest list shows labels and narrows to one', (tester) async {
    await pumpPeopleBody(
      tester,
      _Guests(state: labelledGuests(), list: HostEventGuestList.booked),
    );
    expect(_in('host-event-guest-aanya', 'Member'), findsOneWidget);
    expect(
      _in('host-event-guest-aanya', '10 events with you · Regular · Reliable'),
      findsOneWidget,
    );
    expect(_in('host-event-guest-dev', 'New'), findsOneWidget);
    expect(_in('host-event-guest-kabir', 'Needs confirmation'), findsOneWidget);

    await _choose(tester, HostRosterInsightFilter.regular);
    expect(_narrowedTo('Regular'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('Aanya Sharma'), findsOneWidget);
    expect(find.text('Dev Patel'), findsNothing);
    expect(find.text('Tara Menon'), findsNothing);

    await _choose(tester, HostRosterInsightFilter.all, from: 'Regular');
    expect(find.text('Tara Menon'), findsOneWidget);
  });

  testWidgets('a list nobody has a label on has no filter', (tester) async {
    await pumpPeopleBody(
      tester,
      _Guests(state: labelledGuests(), list: HostEventGuestList.cancelled),
    );
    expect(_narrowedTo('Everyone'), findsNothing);
    expect(find.text('Nobody here yet.'), findsOneWidget);
  });

  testWidgets('offering the next places waits until the whole line shows', (
    tester,
  ) async {
    await pumpPeopleBody(
      tester,
      _Guests(state: labelledGuests(), list: HostEventGuestList.waitlist),
    );
    final offerAll = find.byKey(
      const ValueKey<String>('host-event-guests-offer-all'),
    );
    expect(offerAll, findsOneWidget);
    await _choose(tester, HostRosterInsightFilter.regular);
    expect(find.text('Nikhil Rao'), findsOneWidget);
    expect(offerAll, findsNothing);
  });

  testWidgets('spend labels say what they count', (tester) async {
    await pumpPeopleBody(
      tester,
      _Guests(state: labelledGuests(), list: HostEventGuestList.booked),
    );
    expect(
      find.textContaining('Counts only payments made through'),
      findsNothing,
    );
    await _choose(tester, HostRosterInsightFilter.topCatchSpender);
    expect(
      find.textContaining('Counts only payments made through'),
      findsOneWidget,
    );
  });

  testWidgets('labels that could not be read say so and can be retried', (
    tester,
  ) async {
    var retries = 0;
    await pumpPeopleBody(
      tester,
      _Guests(
        state: labelledGuests(labels: HostEventGuestLabels.unavailable),
        list: HostEventGuestList.booked,
        onRetry: () => retries++,
      ),
    );
    expect(find.textContaining('labels didn’t load'), findsOneWidget);
    await tester.tap(find.text('Load labels again'));
    expect(retries, 1);

    await pumpPeopleBody(
      tester,
      _Guests(
        state: labelledGuests(labels: HostEventGuestLabels.preparing),
        list: HostEventGuestList.booked,
      ),
    );
    expect(find.textContaining('aren’t ready yet'), findsOneWidget);
    expect(find.text('Load labels again'), findsNothing);
  });

  testWidgets('the door greets by label and keeps spend and missed nights '
      'off the screen', (tester) async {
    final labels = <HostRosterInsightFilter>[];
    await pumpPeopleBody(tester, _door(labelledDoor(), onLabel: labels.add));
    expect(_in('door-guest-aanya', 'Member'), findsOneWidget);
    expect(_in('door-guest-aanya', 'Regular'), findsOneWidget);
    expect(find.textContaining('spender'), findsNothing);
    expect(find.textContaining('confirmation'), findsNothing);

    await _choose(tester, HostRosterInsightFilter.member);
    expect(labels, [HostRosterInsightFilter.member]);
  });

  testWidgets('a search at the door looks past the label', (tester) async {
    await pumpPeopleBody(
      tester,
      _door(
        labelledDoor(label: HostRosterInsightFilter.regular),
        onLabel: (_) {},
      ),
    );
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('Dev Patel'), findsNothing);

    await pumpPeopleBody(
      tester,
      _door(
        labelledDoor(label: HostRosterInsightFilter.regular, query: 'dev'),
        onLabel: (_) {},
      ),
    );
    expect(find.text('Dev Patel'), findsOneWidget);
    expect(_narrowedTo('Regular'), findsNothing);
  });

  testWidgets('a label nobody left has can still be put back', (tester) async {
    await pumpPeopleBody(
      tester,
      _door(
        labelledDoor(label: HostRosterInsightFilter.reEngaging),
        onLabel: (_) {},
      ),
    );
    expect(find.text('Nobody has this label'), findsOneWidget);
    await _open(tester, 'Re-engaging');
    // Nobody is an advocate either, and nothing offers it.
    expect(_option(HostRosterInsightFilter.advocate), findsNothing);
    expect(_option(HostRosterInsightFilter.reEngaging), findsOneWidget);
    expect(_option(HostRosterInsightFilter.all), findsOneWidget);
  });
}
