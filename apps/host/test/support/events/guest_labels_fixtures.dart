import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';

import 'events_fixtures.dart';

typedef Label = HostRosterInsightSignal;

HostEventRosterInsight labelled(
  String id,
  Set<Label> labels, {
  int nights = 4,
  HostRosterInsightAvailability availability =
      HostRosterInsightAvailability.ready,
}) => HostEventRosterInsight(
  attendeeId: id,
  contactId: null,
  availability: availability,
  signals: labels,
  priorAttendedEventCount: nights,
  priorExpectedEventCount: nights,
  priorNoShowCount: 0,
  lastAttendedAt: null,
  attendanceRate: null,
  catchSpend: const [],
);

HostEventGuest _guest(
  String id,
  String name,
  Set<Label>? labels, {
  int nights = 4,
}) => HostEventGuest(
  id: id,
  name: name,
  uid: 'u-$id',
  insight: labels == null ? null : labelled(id, labels, nights: nights),
);

/// Six booked guests with a spread of labels, one of them without any yet,
/// and three waiting, of whom one is a regular.
HostEventGuestsState labelledGuests({
  HostEventGuestLabels labels = HostEventGuestLabels.ready,
}) => HostEventGuestsState(
  status: HostEventGuestsStatus.ready,
  event: tonightEvent,
  firstTime: 1,
  labels: labels,
  lists: {
    HostEventGuestList.booked: [
      _guest('aanya', 'Aanya Sharma', {
        Label.member,
        Label.regular,
        Label.reliable,
        Label.advocate,
      }, nights: 10),
      _guest('dev', 'Dev Patel', {Label.firstTime}, nights: 0),
      _guest('kabir', 'Kabir Rao', {Label.needsConfirmation, Label.returning}),
      _guest('rhea', 'Rhea Kapoor', {Label.regular, Label.topCatchSpender}),
      _guest('sameer', 'Sameer Shah', {Label.returning, Label.reEngaging}),
      _guest('tara', 'Tara Menon', null),
    ],
    HostEventGuestList.waitlist: [
      _guest('nikhil', 'Nikhil Rao', {Label.regular}),
      _guest('zoya', 'Zoya Merchant', {Label.returning}),
      _guest('ishaan', 'Ishaan Bose', null),
    ],
  },
);

HostDoorGuest _arriving(
  String id,
  String name,
  Set<Label>? labels, {
  int nights = 4,
}) => HostDoorGuest(
  attendeeId: id,
  name: name,
  status: HostDoorGuestStatus.arriving,
  firstTime: labels?.contains(Label.firstTime) ?? false,
  priorNights: labels == null ? null : nights,
  insight: labels == null ? null : labelled(id, labels, nights: nights),
);

/// The same evening at the door: five to come and nobody in yet.
DoorState labelledDoor({
  HostRosterInsightFilter label = HostRosterInsightFilter.all,
  String query = '',
}) => DoorState(
  status: DoorStatus.content,
  label: label,
  query: query,
  guests: [
    _arriving('aanya', 'Aanya Sharma', {
      Label.member,
      Label.regular,
      Label.topCatchSpender,
    }, nights: 10),
    _arriving('dev', 'Dev Patel', {Label.firstTime}, nights: 0),
    _arriving('kabir', 'Kabir Rao', {Label.needsConfirmation}),
    _arriving('rhea', 'Rhea Kapoor', {Label.regular}),
    _arriving('tara', 'Tara Menon', null),
  ],
);
