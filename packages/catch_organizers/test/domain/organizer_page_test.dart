import 'dart:convert';

import 'package:catch_events/domain/page_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _record() =>
    jsonDecode(
          repoFile(
            'contracts/fixtures/valid/organizer_public_page_doc.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

void main() {
  test('the contract record reads as the page the website shows', () {
    final page = OrganizerPage.fromPage(_record());

    expect(page.organizerId, 'next-proof');
    expect(page.path, '/organizers/next-proof/');
    expect(page.city, 'Indore');
    expect(page.verified, isFalse);
    expect(page.logoUrl, endsWith('/logo.jpg'));
    expect(page.coverUrl, endsWith('/1.jpg'));
    expect(page.photos.map((photo) => photo.thumbnailOrUrl), [
      endsWith('/1-small.jpg'),
      endsWith('/2.jpg'),
    ]);
    expect(page.reviewSummary.rating, 4.5);
    expect(page.latestReviews, isNotEmpty);

    final event = page.upcomingEvents.firstWhere(
      (event) => event.eventId == 'open-upcoming',
    );
    expect(event.activityKind, ActivityKind.socialRun);
    expect(event.place, 'Race Course Road gate');
    expect(event.priceLabel, 'Free');
    expect(event.spotsLeft, 8);
    expect(event.soldBy, isNull);
    // 00:00 UTC is 5:30 in Indore, wherever this test runs.
    expect(event.localStartTime.hour, 5);
    expect(event.localStartTime.minute, 30);
  });

  test('notes come from the record, and an older one has none', () {
    final data = _record()..remove('notes');
    expect(OrganizerPage.fromPage(data).notes, isEmpty);
    data['notes'] = [
      {
        'id': 'note-gate',
        'text': 'We meet at the north gate.',
        'pinned': true,
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 11, 2)),
      },
    ];
    final note = OrganizerPage.fromPage(data).notes.single;
    expect(note.text, 'We meet at the north gate.');
    expect(note.pinned, isTrue);
    expect(note.createdAt.toUtc(), DateTime.utc(2026, 11, 2));
  });

  test('women-led comes from the record, and is off in an older one', () {
    final data = _record();
    expect(OrganizerPage.fromPage(data..remove('womenLed')).womenLed, isFalse);
    data['womenLed'] = true;
    final event = Map<String, dynamic>.from(
      (data['upcomingEvents'] as List).first as Map,
    )..['womenLed'] = true;
    data['upcomingEvents'] = [event];
    final read = OrganizerPage.fromPage(data);
    expect(read.womenLed, isTrue);
    expect(read.upcomingEvents.single.womenLed, isTrue);
  });

  test('area, handle and main activity are shown when the record has them', () {
    final record = _record();
    (record['identity'] as Map<String, dynamic>)
      ..['area'] = 'Vijay Nagar'
      ..['instagramHandle'] = 'nextproof'
      ..['activityKind'] = 'dinner';

    final page = OrganizerPage.fromPage(record);
    expect(page.area, 'Vijay Nagar');
    expect(page.instagramHandle, 'nextproof');
    expect(page.mainActivity, ActivityKind.dinner);
  });

  test('an imported event keeps where it is sold', () {
    final record = _record();
    final page = OrganizerPage.fromPage({
      ...record,
      'upcomingEvents': record['pastMoments'],
    });
    final sold = page.upcomingEvents.last;
    expect(sold.soldBy?.label, 'Luma');
    expect(sold.soldBy?.url.host, 'luma.com');
    expect(sold.spotsLeft, isNull);
  });

  test('an event stays on the page until it ends', () {
    final page = OrganizerPage.fromPage(_record());
    List<String> at(String time) => [
      for (final event in page.comingUpAt(DateTime.parse(time))) event.eventId,
    ];
    expect(at('2026-05-16T00:30:00Z'), contains('open-upcoming'));
    expect(at('2026-05-16T01:10:00Z'), contains('open-upcoming'));
    expect(at('2026-05-16T01:11:00Z'), ['mixer-restricted']);
    expect(at('2026-05-21T00:00:00Z'), isEmpty);
  });

  test('a listing found on public pages offers a claim and a report', () {
    final record = _record();
    final page = OrganizerPage.fromPage(record);
    expect(page.isClaimed, isFalse);
    expect(page.claimPath, '/claim/?listing=next-proof');
    expect(page.reportPath, '/listings/request/?organizer=next-proof');
    // "<name> in <city>" says nothing the heading does not.
    expect(page.headline, isNull);

    (record['identity'] as Map<String, dynamic>)['headline'] =
        'Slow miles and good coffee.';
    (record['claim'] as Map<String, dynamic>)['state'] = 'claimed';
    final claimed = OrganizerPage.fromPage(record);
    expect(claimed.isClaimed, isTrue);
    expect(claimed.claimPath, isNull);
    expect(claimed.headline, 'Slow miles and good coffee.');
  });

  test('a page an organizer made in the Host app has nothing to claim', () {
    final record = _record();
    (record['listing'] as Map<String, dynamic>)['listingVariant'] =
        'appCreatedOrganizer';
    final page = OrganizerPage.fromPage(record);
    expect(page.isClaimed, isTrue);
    expect(page.claimPath, isNull);
  });

  test('pinned links lead and one that has ended is left out', () {
    Map<String, dynamic> link(
      String id, {
      bool pinned = false,
      Object? showUntil,
    }) => {
      'id': id,
      'label': id,
      'subtitle': null,
      'url': 'https://www.example.test/$id/',
      'icon': id == 'shop' ? 'shop' : null,
      'pinned': pinned,
      'showUntil': showUntil,
    };
    final now = DateTime.utc(2026, 6);
    final page = OrganizerPage.fromPage(
      _record()
        ..['links'] = [
          link('shop'),
          link('chat', pinned: true),
          // As the team's preview sends it, and as Firestore does.
          link(
            'ended',
            showUntil: firestoreCallableJsonValue(
              now.subtract(const Duration(seconds: 1)),
            ),
          ),
          link(
            'soon',
            showUntil: Timestamp.fromDate(now.add(const Duration(days: 1))),
          ),
        ],
    );
    final shown = page.linksAt(now);
    expect(shown.map((link) => link.id), ['chat', 'shop', 'soon']);
    expect(shown.first.role, isNull);
    expect(shown[1].role, OrganizerPageLinkRole.shop);
    expect(shown[1].address, 'example.test/shop');
  });

  test('without links of their own the page lists its public sources', () {
    final record = _record();
    (record['listing'] as Map<String, dynamic>)['sources'] = [
      {'type': 'website', 'label': 'Website', 'href': 'https://club.example/'},
      {'type': 'user_supplied', 'label': 'Notes', 'href': 'https://n.example/'},
      {'type': 'website', 'label': 'Old', 'href': 'http://club.example/'},
    ];
    expect(OrganizerPage.fromPage(record).links.map((link) => link.label), [
      'Website',
    ]);
  });

  test('facts leave out intake notes and what the page says elsewhere', () {
    final record = _record();
    (record['listing'] as Map<String, dynamic>)['facts'] = [
      for (final label in [
        'Where we meet',
        'Claim state',
        'Indexing',
        'Location',
        'Instagram',
      ])
        {'label': label, 'value': '$label value'},
    ];
    expect(OrganizerPage.fromPage(record).facts.map((fact) => fact.label), [
      'Where we meet',
    ]);
  });

  test('photos are theirs after the cover, then past events, none twice', () {
    PageEvent past(String name) => PageEvent(
      eventId: name,
      path: '/events/$name/',
      title: name,
      activityKind: ActivityKind.socialRun,
      startTime: DateTime.utc(2026, 5),
      endTime: DateTime.utc(2026, 5, 1, 1),
      timezone: 'Asia/Kolkata',
      place: 'Lakeside',
      priceLabel: 'Free',
      photoUrl: 'https://media.example.test/$name.jpg',
    );
    List<String> moments(
      int photos,
      List<String> events, {
      OrganizerPageClaim claim = OrganizerPageClaim.claimed,
    }) => [
      for (final moment in OrganizerPage(
        organizerId: 'o',
        path: '/organizers/o/',
        name: 'Lantern Lane',
        description: '',
        city: 'Indore',
        verified: false,
        claim: claim,
        photos: [
          for (var index = 1; index <= photos; index++)
            OrganizerPagePhoto(url: 'https://media.example.test/$index.jpg'),
        ],
        pastEvents: [for (final event in events) past(event)],
      ).moments)
        moment.eventTitle ?? '${moment.index}',
    ];

    expect(moments(3, const []), ['2', '3']);
    // The cover alone leaves the section to past events, in even rows.
    expect(moments(1, ['a', 'b', 'c']), ['a', 'b']);
    // The latest event's photo is the cover until they add one.
    expect(moments(0, ['a', 'b']), ['b']);
    // Events in a series often share a photo: it shows once.
    expect(moments(0, ['a', 'b', 'b', 'a']), ['b']);
    // Every photo of theirs shows, however many there are.
    expect(moments(12, ['a']), hasLength(11));
    expect(
      moments(0, ['a', 'b'], claim: OrganizerPageClaim.unclaimed),
      isEmpty,
    );
  });

  test('habits come from the events, once enough of them agree', () {
    PageEvent event(DateTime start, String price, {int? came}) => PageEvent(
      eventId: start.toIso8601String(),
      path: '/events/x/',
      title: 'Run',
      activityKind: ActivityKind.socialRun,
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
      timezone: 'Asia/Kolkata',
      place: 'Lakeside',
      priceLabel: price,
      cameCount: came,
    );
    // 01:00 UTC is 6:30 AM in India.
    final sunday = DateTime.utc(2026, 5, 31, 1);
    final habits = OrganizerPageHabits.of(
      upcoming: [event(sunday, '₹1,200')],
      past: [
        event(sunday.subtract(const Duration(days: 7)), 'Free', came: 20),
        event(sunday.subtract(const Duration(days: 12)), 'Free', came: 0),
        event(sunday.subtract(const Duration(days: 14)), 'Free', came: 31),
      ],
    );
    expect(habits.weekday, DateTime.sunday);
    expect(habits.startTime, const Duration(hours: 6, minutes: 30));
    expect(habits.turnout, 26);
    expect((habits.lowestPrice, habits.highestPrice), (0, 1200));
    expect(habits.mostlyFree, isTrue);

    final one = OrganizerPageHabits.of(
      upcoming: [event(sunday, 'Price on request')],
      past: const [],
    );
    expect(one.weekday, isNull);
    expect(one.turnout, isNull);
    expect(one.lowestPrice, isNull);
  });
}
