import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  home: CatchRoot(
    child: Material(
      child: Center(child: SizedBox(width: 320, child: child)),
    ),
  ),
);

void main() {
  testWidgets('a cover without a photo puts the title on the format colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const CatchEventCard(
          variant: CatchEventCardVariant.cover,
          format: CatchFormat.games,
          formatLabel: 'Trivia',
          title: 'Tuesday Trivia Night',
          when: 'Tue 7:30 PM',
          flag: 'Sold out',
          place: 'Harbour Room',
          price: '₹500',
        ),
      ),
    );
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    expect(find.text('Trivia'), findsOneWidget);
    expect(find.text('Sold out'), findsOneWidget);
    expect(find.text('₹500'), findsOneWidget);
    expect(find.byType(CatchNetworkImage), findsNothing);
  });

  testWidgets('a cover with a photo puts the title under it', (tester) async {
    await tester.pumpWidget(
      _host(
        const CatchEventCard(
          variant: CatchEventCardVariant.compact,
          format: CatchFormat.run,
          formatLabel: 'Social run',
          title: 'Salt Air Social Run',
          imageUrl: 'https://example.com/run.jpg',
        ),
      ),
    );
    expect(find.byType(CatchNetworkImage), findsOneWidget);
    expect(find.text('Salt Air Social Run'), findsOneWidget);
    // The kicker belongs to the colour block, which a photo replaces.
    expect(find.text('Social run'), findsNothing);
  });

  testWidgets('cover and external call onTap', (tester) async {
    var taps = 0;
    for (final variant in [
      CatchEventCardVariant.cover,
      CatchEventCardVariant.external,
    ]) {
      await tester.pumpWidget(
        _host(
          CatchEventCard(
            variant: variant,
            format: CatchFormat.dinner,
            title: 'Long Table Supper',
            linkLabel: 'Tickets',
            onTap: () => taps += 1,
          ),
        ),
      );
      await tester.tap(find.text('Long Table Supper'));
      await tester.pump();
    }
    expect(taps, 2);
  });

  testWidgets('external joins when and place and shows the link words', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const CatchEventCard(
          variant: CatchEventCardVariant.external,
          format: CatchFormat.nightsOut,
          formatLabel: 'Comedy',
          source: 'On Townhall',
          title: 'Open Mic at the Lantern',
          when: 'Fri 9:00 PM',
          place: 'Lantern Hall',
          linkLabel: 'Tickets',
        ),
      ),
    );
    expect(find.text('Fri 9:00 PM · Lantern Hall'), findsOneWidget);
    expect(find.text('On Townhall'), findsOneWidget);
    expect(find.text('Tickets'), findsOneWidget);
    expect(find.byIcon(CatchIcons.openExternal), findsOneWidget);
  });
}
