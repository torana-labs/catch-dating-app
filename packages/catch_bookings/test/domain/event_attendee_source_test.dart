import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoFunctions extends Fake implements FirebaseFunctions {}

void main() {
  test('one guest with a source this build does not know leaves the rest of '
      'the guest list readable', () async {
    final firestore = FakeFirebaseFirestore();
    for (final (id, name, source) in const [
      ('a', 'Asha', 'hostAttested'),
      ('b', 'Bela', 'aSourceAddedLater'),
      ('c', 'Chirag', null),
    ]) {
      await firestore.collection('eventAttendees').doc(id).set({
        'eventId': 'event-1',
        'organizerId': 'organizer-1',
        'displayName': name,
        'searchName': name.toLowerCase(),
        'source': 'hostManual',
        'status': 'registered',
        'revenueAmountMinor': 50000,
        'revenueCurrency': 'INR',
        'revenueSource': source,
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(0),
        'updatedAt': Timestamp.fromMillisecondsSinceEpoch(0),
      });
    }
    final guests = await EventAttendeeRepository(
      firestore,
      _NoFunctions(),
    ).watchForEvent('event-1').first;

    expect(guests.map((guest) => guest.revenueSource), [
      EventAttendeeRevenueSource.hostAttested,
      null,
      null,
    ]);
    expect(guests.map((guest) => guest.revenueAmountMinor), [
      50000,
      50000,
      50000,
    ]);
  });

  test('a pair or team shows its name, and never its id', () async {
    const id = '0123456789abcdef0123456789abcdef';
    final firestore = FakeFirebaseFirestore();
    for (final (name, group) in const [
      ('Asha', id),
      ('Bela', 'Table 4'),
      ('Chirag', null),
    ]) {
      await firestore.collection('eventAttendees').doc(name).set({
        'eventId': 'event-1',
        'organizerId': 'organizer-1',
        'displayName': name,
        'searchName': name.toLowerCase(),
        'source': 'hostManual',
        'status': 'registered',
        'arrivalGroup': group,
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(0),
        'updatedAt': Timestamp.fromMillisecondsSinceEpoch(0),
      });
    }
    final groups = EventAttendeeRepository(firestore, _NoFunctions())
        .watchForEvent('event-1')
        .map((guests) => [for (final guest in guests) guest.arrivalGroup]);
    expect(await groups.first, [null, 'Table 4', null]);

    await firestore.collection('eventEntries').doc(id).set({
      'eventId': 'event-1',
      'name': 'Juniper',
    });
    await expectLater(
      EventAttendeeRepository(firestore, _NoFunctions())
          .watchForEvent('event-1')
          .map((guests) => [for (final guest in guests) guest.arrivalGroup]),
      emitsThrough(['Juniper', 'Table 4', null]),
    );
  });
}
