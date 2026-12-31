// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.
//
// The create flow's draft, filled in for each kind of host the website's
// vertical pages speak to: the start-the-trial bands show the event that host
// would make first, at its own time, place and price.

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/create/create_screen.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_test_support/ui_captures/fixtures/sales_demo_synthetic_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/marketing_host_organizer.dart';
import 'package:flutter/widgets.dart';

/// One vertical's first event, as the host types it: the price is in rupees.
typedef MarketingVerticalDraft = ({
  String name,
  ActivityKind kind,
  String description,
  DateTime start,
  String place,
  int places,
  int price,
});

final marketingVerticalDrafts = <String, MarketingVerticalDraft>{
  'colleges': (
    name: "Freshers' Film Screening",
    kind: ActivityKind.openActivity,
    description:
        'A cult classic in the main auditorium, at the student price. Doors at 7, snacks in the lobby.',
    start: DateTime(2026, 10, 23, 19),
    place: 'Main Auditorium',
    places: 300,
    price: 99,
  ),
  'brands': (
    name: 'Sunday Sneaker Run',
    kind: ActivityKind.socialRun,
    description:
        'An easy 5K with your host, then coffee and a look at the new pairs. Free, with places for sixty.',
    start: DateTime(2026, 10, 25, 7),
    place: 'Carter Road Jetty',
    places: 60,
    price: 0,
  ),
  'communities': (
    name: 'Monthly Book Club',
    kind: ActivityKind.openActivity,
    description:
        "This month's book is short enough to finish in a weekend. Small tables, one question each to start.",
    start: DateTime(2026, 10, 25, 17),
    place: 'The Reading Room',
    places: 24,
    price: 0,
  ),
  'creators': (
    name: 'Sketch and Coffee Meetup',
    kind: ActivityKind.openActivity,
    description:
        'Bring a sketchbook, or borrow one. One prompt, an hour of drawing, then we pass the pages around.',
    start: DateTime(2026, 10, 25, 11),
    place: 'Window Seat Café',
    places: 40,
    price: 350,
  ),
  'nightlife': (
    name: 'Friday Bandra Pub Crawl',
    kind: ActivityKind.barCrawl,
    description:
        'Four bars in small groups, with a new mix at every stop. Last stop by midnight.',
    start: DateTime(2026, 11, 6, 20),
    place: 'The Canteen',
    places: 30,
    price: 799,
  ),
  'outdoors': (
    name: 'Sunday Sunrise Trek',
    kind: ActivityKind.openActivity,
    description:
        'Up to the ridge for sunrise in three groups, each with a lead. Breakfast at the top, back by ten.',
    start: DateTime(2026, 10, 25, 5, 30),
    place: 'Ridge Trailhead',
    places: 30,
    price: 650,
  ),
  'racket-sports': (
    name: 'Friday Pickleball Mixer',
    kind: ActivityKind.pickleball,
    description:
        'Two hours of doubles on four courts. Partners rotate every game, so you play with everyone.',
    start: DateTime(2026, 10, 23, 19, 30),
    place: 'Rally Club',
    places: 16,
    price: 600,
  ),
  'run-clubs': (
    name: 'Sunday 6 AM Social Run',
    kind: ActivityKind.socialRun,
    description:
        '5K along the sea face at three paces, then chai at the corner stall. Everyone finishes together.',
    start: DateTime(2026, 10, 25, 6),
    place: 'Carter Road Jetty',
    places: 60,
    price: 0,
  ),
  'studios': (
    name: 'Saturday Sunrise Yoga',
    kind: ActivityKind.yoga,
    description:
        'An hour of slow flow for every level, mats provided. Stay for coffee after.',
    start: DateTime(2026, 10, 24, 7),
    place: 'Sea Room Studio',
    places: 20,
    price: 500,
  ),
  'supper-clubs': (
    name: 'Supper for Twelve',
    kind: ActivityKind.dinner,
    description:
        'Five courses at one long table. Seats are set so you sit next to someone new.',
    start: DateTime(2026, 10, 24, 20),
    place: 'Harbour Room',
    places: 12,
    price: 2499,
  ),
  'teams': (
    name: 'Friday Team Social',
    kind: ActivityKind.openActivity,
    description:
        'Drinks and small games in groups that mix teams. Colleagues only, from the private link.',
    start: DateTime(2026, 10, 23, 18),
    place: 'Rooftop Terrace',
    places: 80,
    price: 0,
  ),
  'venues': (
    name: 'Thursday Open Mic',
    kind: ActivityKind.openActivity,
    description:
        'Eight slots for music, comedy or poetry. Sign up for a slot or just come and listen.',
    start: DateTime(2026, 10, 22, 20),
    place: 'Harbour Room',
    places: 60,
    price: 200,
  ),
  'workshops': (
    name: 'Pottery Basics Workshop',
    kind: ActivityKind.openActivity,
    description:
        'Twelve seats, six wheels. Throw your first pot, pick a glaze and collect it next Saturday.',
    start: DateTime(2026, 10, 24, 11),
    place: 'Kiln Room',
    places: 12,
    price: 1800,
  ),
};

/// The create flow for [vertical] with everything but the plan filled in, one
/// tap from publishing.
Widget marketingVerticalCreateCapture(String vertical) {
  final values = marketingVerticalDrafts[vertical]!;
  final start = values.start;
  final moves = values.kind == ActivityKind.socialRun;
  final draft = hostMarketingIndiaScenario
      .setupDraft(captureFixtures)
      .copyWith(
        name: values.name,
        activityKind: values.kind.name,
        interactionModel: values.kind.defaultInteractionModel.name,
        customActivityLabel: null,
        description: values.description,
        distance: moves ? '5' : null,
        paceName: moves ? PaceLevel.easy.name : null,
        eventLocalDate: _two([start.year, start.month, start.day], '-'),
        eventLocalStartTime: _two([start.hour, start.minute], ':'),
        selectedDateMillis: start.millisecondsSinceEpoch,
        selectedStartHour: start.hour,
        selectedStartMinute: start.minute,
        meetingPoint: values.place,
        locationDetails: null,
        capacity: '${values.places}',
        price: '${values.price}',
      );
  return CreateScreen(
    organizer: marketingHostOrganizer,
    userId: hostMarketingIndiaScenario.scenario.host.uid,
    initialDraft: draft,
    now: hostMarketingIndiaScenario.clock('planning'),
  );
}

String _two(List<int> parts, String separator) =>
    parts.map((part) => '$part'.padLeft(2, '0')).join(separator);

/// The organiser has no events yet: this is the first one.
List<Object> marketingVerticalCreateOverrides() => <Object>[
  watchEventsForOrganizerProvider(
    marketingHostOrganizer.id,
  ).overrideWith((ref) => Stream.value(const <Event>[])),
];
