import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/page_preview.dart';
import 'scope.dart';

@widgetbook.UseCase(
  name: 'Filter sheet states',
  type: ExploreFilterSheet,
  path: '[Explore]/Controls',
)
Widget exploreFilterSheetStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'ExploreFilterSheet',
    catalogId: 'control.explore.filter_sheet',
    children: [
      WidgetbookPageStateCard(
        label: 'default',
        child: WidgetbookContentFrame(
          child: WidgetbookExploreScope(
            child: const AbsorbPointer(child: ExploreFilterSheet()),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'active filters',
        child: WidgetbookContentFrame(
          child: WidgetbookExploreScope(
            seedFilters: const WidgetbookExploreFilterSeed(
              distance: ExploreDistanceFilter.threeKm,
              joinedOnly: true,
            ),
            child: const AbsorbPointer(child: ExploreFilterSheet()),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Applied filter states',
  type: ExploreAppliedFilterRail,
  path: '[Explore]/Sections',
)
Widget exploreAppliedFilterChipsStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'ExploreAppliedFilterRail',
    catalogId: 'section.explore.applied_filters',
    children: [
      WidgetbookPageStateCard(
        label: 'secondary filters scroll with content',
        description:
            'This row sits under the format chips and scrolls with the content.',
        child: WidgetbookExploreScope(
          child: ExploreAppliedFilterRail(
            filters: const ExploreFilterSelection(
              timeFilter: ExploreTimeFilter.nextWeek,
              distanceFilter: ExploreDistanceFilter.threeKm,
              highRatedOnly: true,
              joinedOnly: true,
              activityTag: 'pickleball',
              area: 'Bandra',
            ),
            actions: ExploreFilterActions(
              showJoinedOnly: true,
              onTimeSelected: (_) {},
              onDistanceFilterSelected: (_) {},
              onToggleJoinedOnly: widgetbookNoop,
              onToggleHighRatedOnly: widgetbookNoop,
              onToggleActivityTag: (_) {},
              onToggleArea: (_) {},
              onClearFilters: widgetbookNoop,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Counted filter action',
  type: CatchIconAction,
  path: '[Explore]/Controls',
)
Widget exploreCountedFilterActionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'CatchIconAction.counted filter action',
    catalogId: 'catch.icon_button',
    children: [
      WidgetbookPageStateCard(
        label: 'inactive',
        child: Center(
          child: CatchIconAction.counted(
            icon: CatchIcons.filters,
            count: 0,
            tooltip: 'Filters',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'active count',
        child: Center(
          child: CatchIconAction.counted(
            icon: CatchIcons.filters,
            count: 3,
            tooltip: 'Filters, 3 active',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
    ],
  );
}
