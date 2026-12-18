@Tags(['golden'])
library;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

CatchThemeMode _themeOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? CatchThemeMode.night
    : CatchThemeMode.day;

const _people = [
  CatchPersonAvatarItem(name: 'Aanya Mehta'),
  CatchPersonAvatarItem(name: 'Kabir Rao'),
  CatchPersonAvatarItem(name: 'Ishaan Sen'),
];

void main() {
  testWidgets('the poster with counts and faces, without faces, bare', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'event_card_family',
      size: const Size(390, 900),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        size: CatchWindowSize.compact,
        child: const Padding(
          padding: EdgeInsets.all(CatchSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.s5,
            children: [
              CatchEventCard(
                format: CatchFormat.games,
                formatLabel: 'Trivia',
                when: 'Tonight · doors at 7:30',
                title: 'Tuesday Trivia Night',
                place: 'Harbour Room, Bandra West',
                counts: [
                  CatchMetricValue(value: '26', label: 'Booked'),
                  CatchMetricValue(value: '4', label: 'Waitlist'),
                  CatchMetricValue(value: '9', label: 'New faces'),
                ],
                people: _people,
                peopleTotal: 26,
              ),
              CatchEventCard(
                format: CatchFormat.run,
                formatLabel: 'Social run',
                when: 'Sun 1 Nov · 6:30 AM',
                title: 'Salt Air Social Run',
                place: 'Carter Road promenade',
                counts: [
                  CatchMetricValue(value: '0', label: 'Booked'),
                  CatchMetricValue(value: '40', label: 'Places'),
                ],
              ),
              CatchEventCard(
                format: CatchFormat.dinner,
                formatLabel: 'Supper club',
                when: 'Wed 4 Nov · 8:00 PM',
                title: 'Long Table Supper',
                place: 'The Pantry, Kala Ghoda',
              ),
            ],
          ),
        ),
      ),
    );
  });

  testWidgets('poster: a long kicker drops under the time badge', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'event_card_poster_long_kicker',
      size: const Size(390, 640),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        size: CatchWindowSize.compact,
        child: const Padding(
          padding: EdgeInsets.all(CatchSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.s5,
            children: [
              CatchEventCard(
                format: CatchFormat.run,
                formatLabel: 'Social run · Harbour Runners Collective',
                when: '6:30 AM – 7:40 AM',
                title: 'Thursday Morning Run',
                place: 'Promenade gate',
              ),
              CatchEventCard(
                format: CatchFormat.games,
                formatLabel:
                    'Board games and trivia with the Lantern Lane crew',
                when: 'Tomorrow · doors at 7:30 PM',
                title: 'Courtyard Board Games',
                place: 'Lantern Lane Cafe',
              ),
            ],
          ),
        ),
      ),
    );
  });

  testWidgets('cover: the title on the format colour, with badges and price', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'event_card_cover',
      size: const Size(390, 820),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        size: CatchWindowSize.compact,
        child: const Padding(
          padding: EdgeInsets.all(CatchSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.s5,
            children: [
              CatchEventCard(
                variant: CatchEventCardVariant.cover,
                format: CatchFormat.dinner,
                formatLabel: 'Supper club',
                when: 'Sat 8:00 PM',
                flag: 'Sold out',
                title: 'Long Table Supper',
                place: 'The Pantry, Kala Ghoda',
                price: '₹1,200',
                people: _people,
                peopleTotal: 18,
                status: CatchEventCardStatus.soldOut,
              ),
              CatchEventCard(
                variant: CatchEventCardVariant.cover,
                format: CatchFormat.run,
                formatLabel: 'Social run',
                when: 'Sun 6:30 AM',
                title: 'Salt Air Social Run',
                place: 'Carter Road promenade',
                price: 'Free',
                status: CatchEventCardStatus.past,
              ),
            ],
          ),
        ),
      ),
    );
  });

  testWidgets('compact: square covers side by side, as in a rail', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'event_card_compact',
      size: const Size(390, 420),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        size: CatchWindowSize.compact,
        child: const Padding(
          padding: EdgeInsets.all(CatchSpacing.s5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CatchSpacing.s3,
            children: [
              Expanded(
                child: CatchEventCard(
                  variant: CatchEventCardVariant.compact,
                  format: CatchFormat.games,
                  formatLabel: 'Trivia',
                  when: 'Tue 7:30 PM',
                  title: 'Tuesday Trivia Night',
                  place: 'Harbour Room',
                  price: '₹500',
                  people: _people,
                  peopleTotal: 26,
                ),
              ),
              Expanded(
                child: CatchEventCard(
                  variant: CatchEventCardVariant.compact,
                  format: CatchFormat.courts,
                  formatLabel: 'Pickleball',
                  when: 'Sat 7:00 AM',
                  flag: 'Live now',
                  title: 'Pickleball Ladder',
                  place: 'Khar Gymkhana courts',
                  price: '₹400',
                  status: CatchEventCardStatus.live,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  });

  testWidgets('external: an outside event that links out', (tester) async {
    await matchCatchGolden(
      tester,
      'event_card_external',
      size: const Size(390, 420),
      builder: (context) => CatchRoot(
        theme: _themeOf(context),
        size: CatchWindowSize.compact,
        child: const Padding(
          padding: EdgeInsets.all(CatchSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.s5,
            children: [
              CatchEventCard(
                variant: CatchEventCardVariant.external,
                format: CatchFormat.nightsOut,
                formatLabel: 'Comedy',
                source: 'On Townhall',
                title: 'Open Mic at the Lantern',
                when: 'Fri 9:00 PM',
                place: 'Lantern Hall, Bandra',
                linkLabel: 'Tickets',
              ),
              CatchEventCard(
                variant: CatchEventCardVariant.external,
                format: CatchFormat.run,
                formatLabel: 'Social run',
                title:
                    'Sea Link Sunrise Run, a long title that wraps to two lines',
                when: 'Sun 5:45 AM',
                linkLabel: 'Tickets',
              ),
            ],
          ),
        ),
      ),
    );
  });
}
