import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/widgets/event_page_section.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime(2026, 6, 1, 9);
  final start = DateTime(2026, 6, 6, 7);

  EventPageState stateFor({bool full = true}) {
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
      bookedCount: full ? 3 : null,
    );
    return eventPageStateFrom(
      page: buildEventPage(
        event,
        organizer: buildOrganizer(),
        reviews: full ? [buildReview()] : const [],
        moreEvents: full
            ? [
                buildEvent(
                  id: 'event-2',
                  startTime: now.add(const Duration(days: 9)),
                  endTime: now.add(const Duration(days: 9, hours: 2)),
                ),
              ]
            : const [],
      ),
      event: event,
      l10n: l10n,
      now: now,
      canWriteReview: full,
    );
  }

  Future<void> pump(
    WidgetTester tester,
    EventPageState state, {
    VoidCallback? onOpenOrganizer,
    VoidCallback? onMessageHost,
    VoidCallback? onWriteReview,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 5000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await pumpEventsTestApp(
      tester,
      CatchRoot(
        child: CatchScreen(
          body: EventDetailBody(
            state: state,
            enableMapNetworkTiles: false,
            onOpenOrganizer: onOpenOrganizer ?? () {},
            onOpenMap: () {},
            onOpenEvent: (_) {},
            onOpenCompanion: () {},
            onInvite: (_) {},
            onWriteReview: onWriteReview,
            onMessageHost: onMessageHost,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double top(WidgetTester tester, Type section) =>
      tester.getTopLeft(find.byType(section)).dy;

  testWidgets('draws the sections in the website order', (tester) async {
    await pump(tester, stateFor());

    final order = [
      l10n.eventPageWhereTitle,
      '3 going · 17 places left',
      l10n.eventPageReviewsTitle,
      'More from Stride Social',
    ];
    for (final text in order) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    final sections = [
      EventIntroSection,
      EventWhereSection,
      EventGoingSection,
      EventOrganizerCard,
      EventPageReviewsSection,
      EventMoreSection,
    ];
    for (var i = 1; i < sections.length; i += 1) {
      expect(
        top(tester, sections[i - 1]),
        lessThan(top(tester, sections[i])),
        reason: '${sections[i - 1]} above ${sections[i]}',
      );
    }
    expect(find.text(l10n.eventPageGoingNote), findsOneWidget);
  });

  testWidgets('leaves out sections with nothing to show', (tester) async {
    await pump(tester, stateFor(full: false));

    expect(find.text(l10n.eventPageWhereTitle), findsWidgets);
    expect(find.text(l10n.eventPageReviewsTitle), findsNothing);
    expect(find.textContaining('going ·'), findsNothing);
    expect(find.text('More from Stride Social'), findsNothing);
    expect(find.text(l10n.eventPageYourPlaceTitle), findsNothing);
  });

  testWidgets('opens the organiser, messages the host and writes a review', (
    tester,
  ) async {
    var opened = 0;
    var messaged = 0;
    var wrote = 0;
    await pump(
      tester,
      stateFor(),
      onOpenOrganizer: () => opened += 1,
      onMessageHost: () => messaged += 1,
      onWriteReview: () => wrote += 1,
    );

    await tester.tap(find.bySemanticsLabel(RegExp('See their page')));
    await tester.tap(find.text(l10n.eventsEventDetailBodyTooltipMessageHost));
    await tester.tap(find.text(l10n.reviewsReviewsSectionLabelWriteAReview));
    await tester.pump();

    expect(opened, 1);
    expect(messaged, 1);
    expect(wrote, 1);
  });
}
