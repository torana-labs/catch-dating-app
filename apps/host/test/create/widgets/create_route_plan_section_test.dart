import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/widgets/create_route_plan_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a route’s shape and who sees the host are picked from lists', (
    tester,
  ) async {
    RouteEventPlan? plan = RouteEventPlan.customWalk;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => CreateRoutePlanSection(
                activityKind: ActivityKind.socialRun,
                plan: plan,
                onChanged: (next) => setState(() => plan = next),
                initialCenter: const LocationCoordinate(19.07, 72.82),
                enableNetworkTiles: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(CreateEventFormKeys.routePlanSummary));
    await pumpFeatureUi(tester);
    expect(find.byKey(CreateEventFormKeys.routePlanSummary), findsNothing);

    Future<void> pick(Key field, String option) async {
      await tester.ensureVisible(find.byKey(field));
      await tester.tap(find.byKey(field));
      await pumpFeatureUi(tester);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is CatchMenuRow && widget.item.label == option,
        ),
      );
      await pumpFeatureUi(tester);
    }

    await pick(CreateEventFormKeys.routeShape, 'Back where you started');
    expect(plan!.routeShape, RouteShape.loop);
    await pick(CreateEventFormKeys.routeShape, 'Somewhere else');
    expect(plan!.routeShape, RouteShape.pointToPoint);
    await pick(CreateEventFormKeys.routeLiveTracking, 'Only the host’s phone');
    expect(plan!.liveTrackingPolicy.mode, RouteLiveTrackingMode.hostOnly);
  });
}
