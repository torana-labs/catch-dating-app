import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/widgets/event_page_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets("the organizer's reply has a line of its own", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: EventPageReviewsSection(
            onRespond: null,
            reviews: [
              EventPageReview(
                review: null,
                name: 'Neha',
                rating: '5 stars',
                body: 'Clear routes.',
                meta: 'May 2026',
                reply: 'Mira replied: See you Sunday.',
                badge: 'Booked on Catch',
                verified: true,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('May 2026'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Mira replied: See you Sunday.')).dy,
      greaterThan(tester.getBottomLeft(find.text('May 2026')).dy),
    );
  });
}
