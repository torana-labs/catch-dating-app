import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/dashboard_home_body.dart';
import 'package:catch_consumer_app/home/your_plans_body.dart';
import 'package:catch_consumer_app/home/your_plans_screen.dart';
import 'package:catch_consumer_app/home/your_plans_day_grid.dart';
import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_test_support/design_fixtures/dashboard_surface_fixtures.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'fixtures.dart';
import 'preview.dart';
import 'scope.dart';

final _now = DashboardSurfaceFixtures.now;

final _organizerNames = <String, String>{
  widgetbookDashboardOrganizer.id: widgetbookDashboardOrganizer.name,
};

void _ignore(Object? _) {}

final _actions = DashboardHomeActions(
  onOpenBooking: _ignore,
  onCheckIn: _ignore,
  onDirections: _ignore,
  onGroupChat: _ignore,
  onStayInTouch: _ignore,
  onReview: _ignore,
  onOpenEvent: _ignore,
  onOpenPlans: () {},
  onExplore: () {},
  onRetryNearYou: () {},
  onRetryFollowing: () {},
);

DashboardFullViewModel _viewModel({bool booked = true}) {
  return buildDashboardFullViewModel(
    signedUpEvents: booked
        ? guestEventCardsOf([widgetbookDashboardNextEvent])
        : const <GuestEventCard>[],
    uid: widgetbookDashboardViewer.uid,
    attendedEventsAsync: AsyncData(
      guestEventCardsOf([DashboardSurfaceFixtures.attendedEvent]),
    ),
    nearYouAsync: AsyncData([DashboardSurfaceFixtures.recommendationEvent]),
    now: _now,
  );
}

@widgetbook.UseCase(
  name: 'Home body states',
  type: DashboardHomeBody,
  path: '[P1 product surfaces]/Dashboard home',
)
Widget dashboardHomeBodyReview(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'DashboardHomeBody',
    contractId: 'dashboard.home.body',
    children: [
      for (final (label, booked) in [
        ('next event, the week and near you', true),
        ('nothing booked yet', false),
      ])
        WidgetbookPageStateCard(
          label: label,
          child: WidgetbookDashboardDeviceFrame(
            child: WidgetbookDashboardScope(
              child: SingleChildScrollView(
                child: DashboardHomeBody(
                  viewModel: _viewModel(booked: booked),
                  now: _now,
                  actions: _actions,
                  organizerNames: _organizerNames,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Home loading',
  type: DashboardHomeSkeleton,
  path: '[P1 product surfaces]/Dashboard home',
)
Widget dashboardHomeSkeletonReview(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'DashboardHomeSkeleton',
    contractId: 'dashboard.home.skeleton',
    children: [
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookDashboardDeviceFrame(child: DashboardHomeSkeleton()),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Your plans states',
  type: YourPlansBody,
  path: '[P1 product surfaces]/Dashboard home',
)
Widget yourPlansBodyReview(BuildContext context) {
  final state = buildYourPlansState(
    signedUp: guestEventCardsOf([widgetbookDashboardNextEvent]),
    savedCards: guestEventCardsOf([
      DashboardSurfaceFixtures.recommendationEvent,
    ]),
    attended: guestEventCardsOf([DashboardSurfaceFixtures.attendedEvent]),
    now: _now,
  );
  return WidgetbookPageCatalogFrame(
    title: 'YourPlansBody',
    contractId: 'dashboard.plans.body',
    children: [
      WidgetbookPageStateCard(
        label: 'booked, saved and nights out',
        child: WidgetbookDashboardDeviceFrame(
          child: SingleChildScrollView(
            child: YourPlansBody(
              state: state,
              onSelectDay: _ignore,
              onOpenEvent: _ignore,
              onAllSaved: () {},
              organizerNames: _organizerNames,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'nothing planned',
        child: WidgetbookDashboardDeviceFrame(
          child: YourPlansBody(
            state: buildYourPlansState(
              signedUp: const <GuestEventCard>[],
              savedCards: const <GuestEventCard>[],
              attended: null,
              now: _now,
            ),
            onSelectDay: _ignore,
            onOpenEvent: _ignore,
            onAllSaved: () {},
            onExplore: () {},
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Your plans days',
  type: YourPlansDayGrid,
  path: '[P1 product surfaces]/Dashboard home',
)
Widget yourPlansDayGridReview(BuildContext context) {
  final today = DateTime(2026, 7, 13);
  final days = [
    for (var index = 0; index < 14; index += 1)
      YourPlansDay(
        date: DateTime(2026, 7, 13 + index),
        booked: index == 2,
        saved: index == 5,
      ),
  ];
  Widget grid() =>
      YourPlansDayGrid(days: days, today: today, onSelectDay: (_) {});
  return WidgetbookPageCatalogFrame(
    title: 'YourPlansDayGrid',
    contractId: 'dashboard.plans.days',
    children: [
      WidgetbookPageStateCard(
        label: 'two weeks',
        child: WidgetbookDashboardDeviceFrame(child: grid()),
      ),
      WidgetbookPageStateCard(
        label: 'double text',
        child: WidgetbookDashboardDeviceFrame(
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 2,
            maxScaleFactor: 2,
            child: grid(),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Your plans loading',
  type: YourPlansSkeleton,
  path: '[P1 product surfaces]/Dashboard home',
)
Widget yourPlansSkeletonReview(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'YourPlansSkeleton',
    contractId: 'dashboard.plans.skeleton',
    children: [
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookDashboardDeviceFrame(child: YourPlansSkeleton()),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Your plans screen',
  type: YourPlansScreen,
  path: '[P1 product surfaces]/Dashboard home',
)
Widget yourPlansScreenReview(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'YourPlansScreen',
    contractId: 'dashboard.plans.screen',
    children: [
      for (final (label, saved) in [
        ('booked and saved', [DashboardSurfaceFixtures.recommendationEvent]),
        ('booked, nothing saved', const <Event>[]),
      ])
        WidgetbookPageStateCard(
          label: label,
          child: WidgetbookDashboardDeviceFrame(
            child: WidgetbookDashboardScope(
              savedEvents: saved,
              child: YourPlansScreen(now: _now),
            ),
          ),
        ),
    ],
  );
}
