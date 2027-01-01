import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = AppLocalizationsEn();

Finder _selectChip(String label, {bool? active}) => find.byWidgetPredicate(
  (widget) =>
      widget is CatchChip &&
      widget.label == label &&
      (active == null || widget.selected == active),
);

void main() {
  testWidgets('a distance without a location says why over the distances', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ExploreFilterSheet(
            locationFailure: DeviceLocationFailure.servicesDisabled,
            onOpenSettings: () => opened += 1,
          ),
        ),
      ),
    );
    final notice = find.byType(CatchNotice);
    expect(
      tester.getBottomLeft(notice).dy,
      lessThan(tester.getTopLeft(_selectChip('Any')).dy),
    );
    await tester.tap(
      find.descendant(of: notice, matching: find.text('Open settings')),
    );
    expect(opened, 1);
  });

  testWidgets('ExploreFilterSheet toggles secondary filter state', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bandraOrganizer = buildOrganizer(
      id: 'area-bandra',
      name: 'Bandra Pacers',
    );
    final juhuOrganizer = buildOrganizer(
      id: 'area-juhu',
      name: 'Tempo Queens',
      area: 'Juhu',
    );
    var filters = const ExploreFilterSelection();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ExploreFilterSheet(
              filters: filters,
              state: ExploreFilterSheetState.from(
                filters: filters,
                sourceOrganizers: [bandraOrganizer, juhuOrganizer],
                l10n: _l10n,
              ),
              onToggleHighRatedOnly: () {
                setState(() {
                  filters = filters.copyWith(
                    highRatedOnly: !filters.highRatedOnly,
                  );
                });
              },
              onToggleActivityTag: (tag) {
                setState(() {
                  filters = filters.copyWith(
                    activityTag: filters.activityTag == tag ? null : tag,
                  );
                });
              },
              onToggleArea: (area) {
                setState(() {
                  filters = filters.copyWith(
                    area: filters.area == area ? null : area,
                  );
                });
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(_selectChip('Rated 4.5+', active: false), findsOneWidget);
    await tester.ensureVisible(_selectChip('Rated 4.5+'));
    await tester.pump();
    await tester.tap(_selectChip('Rated 4.5+'));
    await tester.pump();
    expect(filters.highRatedOnly, isTrue);
    expect(_selectChip('Rated 4.5+', active: true), findsOneWidget);

    Future<void> pick(String field, String option) async {
      final box = find.byKey(ValueKey<String>('explore-filter-$field'));
      await tester.ensureVisible(box);
      await pumpFeatureUi(tester);
      await tester.tap(box);
      await pumpFeatureUi(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(CatchSelectionSheet<String?>),
          matching: find.text(option),
        ),
      );
      await pumpFeatureUi(tester);
    }

    await pick('activity', 'Dinner');
    expect(filters.activityTag, ActivityKind.dinner.name);
    await pick('area', 'Juhu');
    expect(filters.area, 'Juhu');
    expect(find.text('Juhu'), findsOneWidget);
    await pick('area', 'Any');
    expect(filters.area, isNull);
    expect(filters.activityTag, ActivityKind.dinner.name);
  });

  testWidgets('the filters can be changed while the events load', (
    tester,
  ) async {
    var toggled = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ExploreFilterSheet(
            state: ExploreFilterSheetState.from(
              filters: const ExploreFilterSelection(),
              sourceOrganizers: const [],
              l10n: _l10n,
              feedLoading: true,
            ),
            onToggleHighRatedOnly: () => toggled += 1,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Updating events'), findsOneWidget);
    await tester.ensureVisible(_selectChip('Rated 4.5+'));
    await tester.pump();
    await tester.tap(_selectChip('Rated 4.5+'));
    expect(toggled, 1);
  });

  testWidgets('a distance that could not be used says why, beside it', (
    tester,
  ) async {
    var settingsOpened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ExploreFilterSheet(
            locationFailure: DeviceLocationFailure.servicesDisabled,
            onOpenSettings: () => settingsOpened += 1,
            onDistanceFilterSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text(_l10n.exploreExploreMapScreenMessageLocationServicesDisabled),
      findsOneWidget,
    );
    await tester.tap(
      find.text(_l10n.exploreExploreMapScreenActionOpenSettings),
    );
    expect(settingsOpened, 1);
  });

  testWidgets('ExploreAppliedFilterRail removes visible applied filters', (
    tester,
  ) async {
    var filters = const ExploreFilterSelection(
      distanceFilter: ExploreDistanceFilter.threeKm,
      area: 'Bandra',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ExploreAppliedFilterRail(
              filters: filters,
              showJoinedOnly: true,
              onDistanceFilterSelected: (distance) => setState(
                () => filters = filters.copyWith(distanceFilter: distance),
              ),
              onToggleJoinedOnly: null,
              onToggleHighRatedOnly: null,
              onToggleActivityTag: null,
              onToggleArea: (area) =>
                  setState(() => filters = filters.copyWith(area: null)),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Events within 3 km'), findsOneWidget);
    expect(find.text('Bandra'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('explore-applied-distance')));
    await tester.pump();

    expect(filters.distanceFilter, ExploreDistanceFilter.any);
    expect(find.text('Events within 3 km'), findsNothing);
    expect(find.text('Bandra'), findsOneWidget);
  });
}
