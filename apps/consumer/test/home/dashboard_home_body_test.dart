import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/dashboard_home_body.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// DashboardHomeBody draws Home from its view model alone; these tests drive
// it without providers and record what each action asks the screen to do.

final _now = DateTime(2026, 5, 13, 12);

void main() {
  group('DashboardHomeBody next up', () {
    testWidgets('labels the next booking by day and opens it', (tester) async {
      final actions = _RecordingActions();
      final event = buildEvent(
        id: 'tomorrow',
        name: 'Lantern quiz night',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 14, 19),
      );

      await _pumpBody(
        tester,
        viewModel: _viewModel(signedUp: [event]),
        actions: actions,
        organizerNames: const {'club-1': 'Lantern Lane Social'},
      );

      final next = find.byKey(const ValueKey<String>('dashboard-home-next'));
      expect(
        find.descendant(of: next, matching: find.text('Tomorrow')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: next, matching: find.text(event.title)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: next,
          matching: find.textContaining('Lantern Lane Social'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(DashboardHomeBody.actionKey('checkIn')), findsNothing);

      await tester.tap(find.byKey(DashboardHomeBody.actionKey('viewEvent')));
      await tester.tap(find.byKey(DashboardHomeBody.actionKey('directions')));
      await tester.tap(find.text(event.title));
      expect(actions.calls, [
        'booking tomorrow',
        'directions tomorrow',
        'booking tomorrow',
      ]);
    });

    testWidgets('uses the weekday within the week and Next up beyond it', (
      tester,
    ) async {
      final inWeek = buildEvent(
        id: 'saturday',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 16, 10),
      );
      await _pumpBody(tester, viewModel: _viewModel(signedUp: [inWeek]));
      expect(find.text('Saturday'), findsOneWidget);

      final later = buildEvent(
        id: 'later',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 28, 10),
      );
      await _pumpBody(tester, viewModel: _viewModel(signedUp: [later]));
      expect(find.text('Next up'), findsOneWidget);
      final card = guestEventCardOf(later);
      // Beyond the week the card carries the date as well as the time.
      expect(
        find.text('${card.longDateLabel} · ${card.timeRangeLabel}'),
        findsOneWidget,
      );
    });

    testWidgets('calls a booking that starts this evening Tonight', (
      tester,
    ) async {
      final event = buildEvent(
        id: 'tonight',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 13, 19),
      );
      await _pumpBody(tester, viewModel: _viewModel(signedUp: [event]));
      expect(find.text('Tonight'), findsOneWidget);
    });

    testWidgets('shows group chat only where there is room', (tester) async {
      final actions = _RecordingActions();
      final event = buildEvent(
        id: 'chat-event',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 14, 19),
      );
      final viewModel = _viewModel(signedUp: [event]);

      await _pumpBody(tester, viewModel: viewModel, actions: actions);
      expect(
        find.byKey(DashboardHomeBody.actionKey('groupChat')),
        findsNothing,
      );

      await _pumpBody(
        tester,
        viewModel: viewModel,
        actions: actions,
        size: CatchWindowSize.medium,
      );
      final groupChat = find.byKey(DashboardHomeBody.actionKey('groupChat'));
      expect(groupChat, findsOneWidget);
      expect(find.text('Group chat'), findsOneWidget);

      await tester.tap(groupChat);
      expect(actions.calls, ['group chat chat-event']);
    });
  });

  group('DashboardHomeBody check-in', () {
    final event = buildEvent(
      id: 'arriving',
      bookedCount: 1,
      startTime: _now.add(const Duration(minutes: 5)),
    );

    testWidgets('offers check-in once doors open', (tester) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(signedUp: [event]),
        actions: actions,
      );

      expect(
        find.byKey(DashboardHomeBody.actionKey('viewEvent')),
        findsNothing,
      );
      final checkIn = find.byKey(DashboardHomeBody.actionKey('checkIn'));
      expect(
        tester.widget<CatchButton>(checkIn).status,
        CatchButtonStatus.idle,
      );

      await tester.tap(checkIn);
      expect(actions.calls, ['check in arriving']);
    });

    testWidgets('a pending check-in shows loading and ignores taps', (
      tester,
    ) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(signedUp: [event]),
        actions: actions,
        checkIn: const DashboardCheckInState(isPending: true),
      );

      final checkIn = find.byKey(DashboardHomeBody.actionKey('checkIn'));
      final button = tester.widget<CatchButton>(checkIn);
      expect(button.status, CatchButtonStatus.loading);
      // No handler, so a tap cannot start a second check-in.
      expect(button.onPressed, isNull);
      expect(actions.calls, isEmpty);
    });

    testWidgets('a failed check-in shows the error with a retry', (
      tester,
    ) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(signedUp: [event]),
        actions: actions,
        checkIn: DashboardCheckInState(error: StateError('Check-in failed')),
      );

      expect(
        find.text('Something went wrong. Please try again.'),
        findsWidgets,
      );
      await tester.tap(find.text('Try again'));
      expect(actions.calls, ['reset check-in']);
    });

    testWidgets('a check-in error stays hidden until check-in is open', (
      tester,
    ) async {
      final later = buildEvent(
        id: 'later',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 14, 19),
      );
      await _pumpBody(
        tester,
        viewModel: _viewModel(signedUp: [later]),
        checkIn: DashboardCheckInState(error: StateError('Check-in failed')),
      );

      expect(find.text('Try again'), findsNothing);
    });
  });

  group('DashboardHomeBody your week', () {
    testWidgets(
      'with nothing booked, offers Explore and not an empty Your plans',
      (tester) async {
        final actions = _RecordingActions();
        await _pumpBody(tester, viewModel: _viewModel(), actions: actions);

        expect(find.text('Nothing booked yet'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('dashboard-home-next')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('dashboard-home-week')),
          findsNothing,
        );

        await tester.tap(find.byKey(DashboardHomeBody.actionKey('findEvent')));
        expect(find.byKey(DashboardHomeBody.actionKey('plans')), findsNothing);
        expect(actions.calls, ['explore']);
      },
    );

    testWidgets('lists later bookings this week as rows', (tester) async {
      final actions = _RecordingActions();
      final first = buildEvent(
        id: 'first',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 14, 9),
      );
      final second = buildEvent(
        id: 'second',
        name: 'Courtyard board games',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 15, 18, 30),
      );
      await _pumpBody(
        tester,
        viewModel: _viewModel(signedUp: [second, first]),
        actions: actions,
        organizerNames: const {'club-1': 'Lantern Lane Social'},
      );

      final row = find.byKey(
        const ValueKey<String>('dashboard-home-booking-second'),
      );
      final indexRow = tester.widget<CatchIndexRow>(row);
      expect(indexRow.title, 'Courtyard board games');
      expect(indexRow.meta, contains('Lantern Lane Social'));
      expect(indexRow.date?.date, '15');

      await tester.tap(row);
      expect(actions.calls, ['booking second']);
    });
  });

  group('DashboardHomeBody after-event prompts', () {
    final attended = buildEvent(
      id: 'attended',
      name: 'Harbour supper club',
      checkedInCount: 4,
      startTime: _now.subtract(const Duration(hours: 4)),
      endTime: _now.subtract(const Duration(hours: 2)),
    );

    testWidgets('asks to stay in touch and for a review', (tester) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(attended: [attended]),
        actions: actions,
      );

      final window = find.byKey(
        const ValueKey<String>('dashboard-home-window-attended'),
      );
      final review = find.byKey(
        const ValueKey<String>('dashboard-home-review-attended'),
      );
      expect(
        find.text('Stay in touch from Harbour supper club?'),
        findsOneWidget,
      );
      expect(find.textContaining('22 hours left'), findsOneWidget);
      expect(find.text('How was Harbour supper club?'), findsOneWidget);

      await tester.tap(window);
      await tester.tap(review);
      expect(actions.calls, ['stay in touch attended', 'review attended']);
    });

    testWidgets('drops the review once it is written', (tester) async {
      await _pumpBody(
        tester,
        viewModel: _viewModel(
          attended: [attended],
          reviews: [buildReview(eventId: attended.id)],
        ),
      );

      expect(
        find.byKey(const ValueKey<String>('dashboard-home-window-attended')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('dashboard-home-review-attended')),
        findsNothing,
      );
    });

    testWidgets('a failed read of nights out says so and tries again', (
      tester,
    ) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: buildDashboardFullViewModel(
          signedUpEvents: const [],
          uid: 'runner-1',
          attendedEventsAsync: AsyncError(Exception('boom'), StackTrace.empty),
          now: _now,
        ),
        actions: actions,
      );

      expect(find.text('We couldn’t load past events'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(actions.calls, ['retry after event']);
    });

    testWidgets('asks for no review until the reviews are read', (
      tester,
    ) async {
      for (final reviews in <AsyncValue<List<Review>>>[
        const AsyncLoading(),
        AsyncError(Exception('boom'), StackTrace.empty),
      ]) {
        await _pumpBody(
          tester,
          viewModel: buildDashboardFullViewModel(
            signedUpEvents: const [],
            uid: 'runner-1',
            attendedEventsAsync: AsyncData(guestEventCardsOf([attended])),
            reviewsByUserAsync: reviews,
            now: _now,
          ),
        );

        expect(
          find.byKey(const ValueKey<String>('dashboard-home-review-attended')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('dashboard-home-window-attended')),
          findsOneWidget,
        );
        expect(
          find.text('We couldn’t load past events'),
          reviews.hasError ? findsOneWidget : findsNothing,
        );
      }
    });

    testWidgets('shows no prompts tile without windows or reviews', (
      tester,
    ) async {
      await _pumpBody(tester, viewModel: _viewModel());
      expect(
        find.byKey(const ValueKey<String>('dashboard-home-after-event')),
        findsNothing,
      );
    });
  });

  group('DashboardHomeBody discovery', () {
    final nearEvent = buildEvent(
      id: 'near',
      organizerId: 'club-2',
      name: 'Rooftop sketch walk',
      capacityLimit: 12,
      bookedCount: 4,
      startTime: DateTime(2026, 5, 15, 18),
    );
    final fullEvent = buildEvent(
      id: 'full',
      organizerId: 'club-3',
      name: 'Courtyard board games',
      capacityLimit: 2,
      bookedCount: 2,
      priceInPaise: 50000,
      startTime: DateTime(2026, 5, 20, 18),
    );

    testWidgets('lists events near the guest and opens them', (tester) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(
          signedUp: [
            buildEvent(
              id: 'booked',
              bookedCount: 1,
              startTime: DateTime(2026, 5, 14, 9),
            ),
          ],
          nearYou: AsyncData([nearEvent]),
        ),
        actions: actions,
      );

      expect(find.text('This week near you'), findsOneWidget);
      final card = find.byKey(
        const ValueKey<String>('dashboard-home-near-you-near'),
      );
      await tester.ensureVisible(card);
      await tester.pump();
      expect(
        find.descendant(of: card, matching: find.text('Rooftop sketch walk')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Free')),
        findsOneWidget,
      );

      await tester.tap(card);
      final explore = find.byKey(DashboardHomeBody.actionKey('explore'));
      await tester.ensureVisible(explore);
      await tester.pump();
      await tester.tap(explore);
      expect(actions.calls, ['event near', 'explore']);
    });

    testWidgets('with nothing booked, Explore is offered once', (tester) async {
      await _pumpBody(
        tester,
        viewModel: _viewModel(nearYou: AsyncData([nearEvent])),
      );

      expect(find.text('Rooftop sketch walk'), findsOneWidget);
      expect(
        find.byKey(DashboardHomeBody.actionKey('findEvent')),
        findsOneWidget,
      );
      expect(find.byKey(DashboardHomeBody.actionKey('explore')), findsNothing);
    });

    testWidgets('a loading near-you read shows placeholders, not Explore', (
      tester,
    ) async {
      await _pumpBody(
        tester,
        viewModel: _viewModel(nearYou: const AsyncLoading<List<Event>>()),
        // The placeholders shimmer, so the frames never settle.
        settle: false,
      );

      expect(
        find.byKey(const ValueKey<String>('dashboard-home-near-you')),
        findsOneWidget,
      );
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byKey(DashboardHomeBody.actionKey('explore')), findsNothing);
    });

    testWidgets('a failed near-you read retries on its own', (tester) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(
          nearYou: AsyncError<List<Event>>(Exception('boom'), StackTrace.empty),
        ),
        actions: actions,
      );

      final section = find.byKey(
        const ValueKey<String>('dashboard-home-near-you'),
      );
      final retry = find.descendant(
        of: section,
        matching: find.text('Try again'),
      );
      await tester.ensureVisible(retry);
      await tester.pump();
      await tester.tap(retry);
      expect(actions.calls, ['retry near you']);
      expect(find.byKey(DashboardHomeBody.actionKey('explore')), findsNothing);
    });

    testWidgets('lists followed organisers events with how full they are', (
      tester,
    ) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(following: AsyncData([nearEvent, fullEvent])),
        actions: actions,
      );

      expect(find.text('From organizers you follow'), findsOneWidget);
      final openRow = find.byKey(
        const ValueKey<String>('dashboard-home-following-near'),
      );
      final fullRow = find.byKey(
        const ValueKey<String>('dashboard-home-following-full'),
      );
      await tester.ensureVisible(fullRow);
      await tester.pump();

      final open = tester.widget<CatchIndexRow>(openRow);
      expect(open.title, 'Rooftop sketch walk');
      expect(
        tester
            .widget<Text>(
              find.descendant(of: openRow, matching: find.text('8 left')),
            )
            .style
            ?.color,
        CatchIndexRowTone.neutral.textTone.color(CatchTokens.light),
      );
      expect(open.meta, contains('Free'));
      expect(open.progress?.value, 4);
      expect(open.progress?.max, 12);

      final full = tester.widget<CatchIndexRow>(fullRow);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: fullRow, matching: find.text('Full')),
            )
            .style
            ?.color,
        CatchIndexRowTone.danger.textTone.color(CatchTokens.light),
      );
      expect(full.meta, isNot(contains('Free')));

      await tester.tap(fullRow);
      expect(actions.calls, ['event full']);
    });

    testWidgets('a failed following read retries on its own', (tester) async {
      final actions = _RecordingActions();
      await _pumpBody(
        tester,
        viewModel: _viewModel(
          following: AsyncError<List<Event>>(
            Exception('boom'),
            StackTrace.empty,
          ),
        ),
        actions: actions,
      );

      final section = find.byKey(
        const ValueKey<String>('dashboard-home-following'),
      );
      final retry = find.descendant(
        of: section,
        matching: find.text('Try again'),
      );
      await tester.ensureVisible(retry);
      await tester.pump();
      await tester.tap(retry);
      expect(actions.calls, ['retry following']);
    });

    testWidgets('empty discovery reads leave both sections out', (
      tester,
    ) async {
      await _pumpBody(tester, viewModel: _viewModel());

      expect(
        find.byKey(const ValueKey<String>('dashboard-home-near-you')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('dashboard-home-following')),
        findsNothing,
      );
    });

    testWidgets('expanded windows put discovery in its own pane', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1400, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await _pumpBody(
        tester,
        viewModel: _viewModel(
          signedUp: [
            buildEvent(
              id: 'booked',
              bookedCount: 1,
              startTime: DateTime(2026, 5, 14, 9),
            ),
          ],
          following: AsyncData([nearEvent]),
        ),
        size: CatchWindowSize.expanded,
      );

      expect(find.byType(CatchPaneLayout), findsOneWidget);
      final plans = tester.getTopLeft(
        find.byKey(DashboardHomeBody.actionKey('plans')),
      );
      final following = tester.getTopLeft(
        find.byKey(const ValueKey<String>('dashboard-home-following')),
      );
      expect(following.dx, greaterThan(plans.dx));
    });
  });
}

DashboardFullViewModel _viewModel({
  List<Event> signedUp = const [],
  List<Event> attended = const [],
  List<Review> reviews = const [],
  AsyncValue<List<Event>> nearYou = const AsyncData<List<Event>>([]),
  AsyncValue<List<Event>> following = const AsyncData<List<Event>>([]),
}) => buildDashboardFullViewModel(
  signedUpEvents: guestEventCardsOf(signedUp),
  uid: 'runner-1',
  attendedEventsAsync: AsyncData(guestEventCardsOf(attended)),
  reviewsByUserAsync: AsyncData(reviews),
  nearYouAsync: nearYou,
  followingAsync: following,
  now: _now,
);

Future<void> _pumpBody(
  WidgetTester tester, {
  required DashboardFullViewModel viewModel,
  _RecordingActions? actions,
  Map<String, String> organizerNames = const {},
  DashboardCheckInState checkIn = DashboardCheckInState.idle,
  CatchWindowSize size = CatchWindowSize.compact,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: CatchRoot(
        size: size,
        child: CatchScreen(
          body: DashboardHomeBody(
            viewModel: viewModel,
            now: _now,
            actions: (actions ?? _RecordingActions()).actions,
            organizerNames: organizerNames,
            checkIn: checkIn,
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await pumpFeatureUi(tester);
  } else {
    await tester.pump();
  }
}

class _RecordingActions {
  final calls = <String>[];

  late final actions = DashboardHomeActions(
    onOpenBooking: (event) => calls.add('booking ${event.eventId}'),
    onCheckIn: (event) => calls.add('check in ${event.eventId}'),
    onDirections: (event) => calls.add('directions ${event.eventId}'),
    onGroupChat: (event) => calls.add('group chat ${event.eventId}'),
    onStayInTouch: (event) => calls.add('stay in touch ${event.eventId}'),
    onReview: (event) => calls.add('review ${event.eventId}'),
    onOpenEvent: (event) => calls.add('event ${event.id}'),
    onOpenPlans: () => calls.add('plans'),
    onExplore: () => calls.add('explore'),
    onRetryNearYou: () => calls.add('retry near you'),
    onRetryFollowing: () => calls.add('retry following'),
    onRetryAfterEvent: () => calls.add('retry after event'),
    onResetCheckInError: () => calls.add('reset check-in'),
  );
}
