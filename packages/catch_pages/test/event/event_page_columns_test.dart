import 'package:catch_bookings/data/event_entry_repository.dart';
import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/event_action_keys.dart';
import 'package:catch_pages/event/event_book_sheet.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_pages/event/widgets/event_booking_dock.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = AppLocalizationsEn();

class _FakeEntries extends Fake implements EventEntryRepository {
  final started = <String?>[];

  @override
  Future<EventEntryView> view(String eventId, {String? entryId}) async =>
      const EventEntryView(
        kind: EventEntryKind.team,
        holdsPlace: true,
        open: true,
        mine: null,
        invited: null,
      );

  @override
  Future<EventEntryView> start(String eventId, {String? name}) {
    started.add(name);
    return view(eventId);
  }
}

/// The booking stands beside the event on a wide window and in the bar on a
/// narrower one: always in one of the two, and with nothing lost in between.
void main() {
  final start = DateTime(2030, 6, 6, 7);
  final now = start.subtract(const Duration(days: 2));
  final event = buildEvent(startTime: start, priceInPaise: 0);

  Future<void> open(
    WidgetTester tester, {
    required double width,
    required EventViewerState viewer,
    EventParticipation? participation,
    EventEntryRepository? entries,
  }) async {
    tester.view
      ..physicalSize = Size(width, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpEventsTestApp(
      tester,
      EventDetailScreen(
        enableMapNetworkTiles: false,
        organizerId: event.organizerId,
        eventId: event.id,
      ),
      overrides: [
        appClockProvider.overrideWithValue(AppClock.custom(() => now)),
        fetchOrganizerProvider(
          event.organizerId,
        ).overrideWith((ref) async => buildOrganizer()),
        eventViewerStateProvider(
          event.id,
          'runner-1',
        ).overrideWithValue(AsyncData(viewer)),
        watchCrossPathsEventConsentProvider(
          event.id,
          'runner-1',
        ).overrideWith((ref) => Stream.value(null)),
        eventChatAccessProvider(event.id).overrideWithValue(
          const AsyncError(PermissionException('denied'), StackTrace.empty),
        ),
        eventDetailViewModelProvider(event.id).overrideWith(
          (ref) => AsyncData(
            EventDetailViewModel(
              page: buildEventPage(event),
              event: event,
              userProfile: buildUser(),
              reviews: const [],
              isAuthenticated: true,
              isHost: false,
              isSaved: false,
              participation: participation,
            ),
          ),
        ),
        paymentRepositoryProvider.overrideWithValue(FakePaymentRepository()),
        if (entries != null)
          eventEntryRepositoryProvider.overrideWithValue(entries),
      ],
    );
    await pumpFeatureUi(tester);
  }

  testWidgets('a wide window books beside the event, with no bar', (
    tester,
  ) async {
    await open(tester, width: 1200, viewer: viewerFixture());

    expect(find.byType(CatchDock), findsNothing);
    final book = find.byKey(EventActionKeys.bookButton);
    expect(
      find.ancestor(of: book, matching: find.byType(EventBookingCard)),
      findsOneWidget,
    );
    await tester.tap(book);
    await pumpFeatureUi(tester);
    expect(find.byType(EventBookSheet), findsOneWidget);
  });

  testWidgets('a cutout at the side never takes the booking away', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(left: 48);
    for (final width in [959.0, 980.0, 1007.0, 1008.0, 1100.0]) {
      await open(tester, width: width, viewer: viewerFixture());
      expect(
        find.byKey(EventActionKeys.bookButton),
        findsOneWidget,
        reason: '$width wide',
      );
    }
  });

  testWidgets('a team named while the window changes its columns is started', (
    tester,
  ) async {
    final entries = _FakeEntries();
    await open(
      tester,
      width: 1200,
      viewer: viewerFixture(admission: 'nativeParticipation'),
      participation: buildEventParticipation(
        event: event,
        uid: 'runner-1',
        status: EventParticipationStatus.signedUp,
      ),
      entries: entries,
    );
    final row = find.widgetWithText(CatchLinkRow, _l10n.eventEntryTeamStart);
    await tester.ensureVisible(row);
    await tester.tap(row);
    await pumpFeatureUi(tester);

    tester.view.physicalSize = const Size(700, 1400);
    await pumpFeatureUi(tester);
    await tester.tap(
      find.widgetWithText(CatchButton, _l10n.eventEntryTeamStart),
    );
    await pumpFeatureUi(tester);
    expect(entries.started, hasLength(1));
  });

  testWidgets('beside the event too, one answer waits for the other', (
    tester,
  ) async {
    final answers = <String>[];
    Future<void> show({required bool accepts, required bool declines}) =>
        tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: EventBookingCard(
                content: EventBookingDock(
                  label: 'Accept',
                  isLoading: accepts,
                  onPressed: () => answers.add('accept'),
                  secondary: CatchDockAction(
                    label: 'Decline',
                    loading: declines,
                    onPressed: () => answers.add('decline'),
                  ),
                ).content,
              ),
            ),
          ),
        );

    await show(accepts: true, declines: false);
    await tester.tap(find.text('Decline'));
    await show(accepts: false, declines: true);
    await tester.tap(find.text('Accept'));
    expect(answers, isEmpty);
    await show(accepts: false, declines: false);
    await tester.tap(find.text('Decline'));
    expect(answers, ['decline']);
  });
}
