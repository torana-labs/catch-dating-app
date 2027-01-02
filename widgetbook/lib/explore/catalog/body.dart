import 'package:catch_consumer_app/explore/explore_body.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import '../../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'preview.dart';

ExploreState _state({
  CityData city = widgetbookExploreMumbai,
  ExploreFilterSelection filters = const ExploreFilterSelection(),
  String query = '',
  CatchAsyncState<ExploreFeedViewModel>? feed,
}) => ExploreState.from(
  city: city,
  filters: filters,
  query: query,
  feed:
      feed ??
      CatchAsyncState.data(
        ExploreFeedViewModel(
          items: List.unmodifiable(widgetbookExploreFeedItems),
        ),
      ),
  organizers: CatchAsyncState.data(
    ExploreViewModel.partition(
      organizers: widgetbookExploreOrganizers,
      joinedOrganizerIds: widgetbookExploreJoinedOrganizerIds,
    ),
  ),
  now: widgetbookExploreNow,
  authResolved: true,
  uid: widgetbookExploreViewerUid,
);

Widget _body(ExploreState state) => CatchScreen(
  body: ExploreBody(
    onRetry: () {},
    state: state,
    now: widgetbookExploreNow,
    onQueryChanged: (_) {},
    filterCount: state.sheetFilterCount,
    onFilter: () {},
    onFormatSelected: (_) {},
    onOpenEntry: (_) {},
    onOpenOrganizer: (_) {},
    onFollow: (_) {},
    onLoadMore: () {},
    onChangeCity: () {},
    filterActions: ExploreFilterActions(
      showJoinedOnly: true,
      onTimeSelected: (_) {},
      onDistanceFilterSelected: (_) {},
      onToggleJoinedOnly: () {},
      onToggleHighRatedOnly: () {},
      onToggleActivityTag: (_) {},
      onToggleArea: (_) {},
      onClearFilters: () {},
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Body states',
  type: ExploreBody,
  path: '[Explore]/Sections',
)
Widget exploreBodyStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'ExploreBody',
    catalogId: 'section.explore.body',
    children: [
      WidgetbookPageStateCard(
        label: 'this week',
        description:
            'Format chips, Tonight as covers, later days as a rail of '
            'compact cards, then organisers near you.',
        child: WidgetbookExploreDeviceFrame(child: _body(_state())),
      ),
      WidgetbookPageStateCard(
        label: 'wide window',
        description:
            'Format and time chips in one row, the week in rows of cards.',
        child: WidgetbookViewportFrame.constrainedDevice(
          size: const Size(
            WidgetbookPreviewLayout.desktopChromeWidth,
            WidgetbookPreviewLayout.desktopChromeHeight,
          ),
          child: _body(_state()),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'filters applied',
        child: WidgetbookExploreDeviceFrame(
          child: _body(
            _state(
              filters: const ExploreFilterSelection(
                distanceFilter: ExploreDistanceFilter.threeKm,
                highRatedOnly: true,
              ),
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: _body(
            const ExploreState.loading(
              city: widgetbookExploreMumbai,
              filters: ExploreFilterSelection(),
              query: '',
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'search with no results',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: _body(
            _state(
              query: 'supper club near the sea',
              feed: const CatchAsyncState.data(ExploreFeedViewModel(items: [])),
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'city launching soon',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: _body(_state(city: widgetbookExploreDelhi)),
        ),
      ),
    ],
  );
}
