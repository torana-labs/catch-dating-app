import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/explore/presentation/explore_feed_view_model.dart';
import 'package:catch_dating_app/explore/presentation/explore_screen.dart';
import 'package:catch_dating_app/explore/presentation/explore_view_model.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import '../../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'preview.dart';
import 'scope.dart';

@widgetbook.UseCase(
  name: 'Screen states',
  type: ExploreScreen,
  path: '[Explore]/Screen',
)
Widget exploreScreenStates(BuildContext context) {
  final screen = ExploreScreen(now: widgetbookExploreNow);
  return WidgetbookScrollCatalogFrame(
    title: 'ExploreScreen',
    catalogId: 'screen.explore.discovery',
    children: [
      WidgetbookPageStateCard(
        label: 'this week',
        description:
            'Search, format chips, then Tonight, This weekend and Coming up, '
            'with organisers near you under the events.',
        child: WidgetbookExploreDeviceFrame(
          child: WidgetbookExploreScope(child: screen),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'wide window',
        description:
            'Search in the top bar, format and time chips in one row, the '
            'week as one grid.',
        child: WidgetbookViewportFrame.constrainedDevice(
          size: const Size(
            WidgetbookPreviewLayout.desktopChromeWidth,
            WidgetbookPreviewLayout.desktopChromeHeight,
          ),
          child: WidgetbookExploreScope(child: screen),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'one format',
        child: WidgetbookExploreDeviceFrame(
          child: WidgetbookExploreScope(
            seedFilters: const WidgetbookExploreFilterSeed(
              format: CatchFormat.run,
            ),
            child: screen,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: WidgetbookExploreScope(
            viewModel: const AsyncLoading<ExploreViewModel>(),
            feed: const AsyncLoading<ExploreFeedViewModel>(),
            child: screen,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'feed error',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: WidgetbookExploreScope(
            feed: AsyncError<ExploreFeedViewModel>(
              StateError('Widgetbook feed failed'),
              StackTrace.empty,
            ),
            child: screen,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'organisers failed, events still show',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: WidgetbookExploreScope(
            sourceOrganizers: AsyncError<List<Organizer>>(
              StateError('Widgetbook organisers failed'),
              StackTrace.empty,
            ),
            viewModel: AsyncError<ExploreViewModel>(
              StateError('Widgetbook organisers failed'),
              StackTrace.empty,
            ),
            child: screen,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'search with no results',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: WidgetbookExploreScope(
            searchQuery: 'supper club near the sea',
            viewModel: const AsyncData(
              ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
            ),
            feed: const AsyncData(ExploreFeedViewModel(items: [])),
            child: screen,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'city launching soon',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.exploreRoutePreviewHeight,
          child: WidgetbookExploreScope(
            city: widgetbookExploreDelhi,
            child: screen,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'signed out',
        child: WidgetbookExploreDeviceFrame(
          child: WidgetbookExploreScope(uid: null, child: screen),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'text scale 2.0',
        child: WidgetbookExploreMediaOverride(
          textScaler: const TextScaler.linear(2),
          child: WidgetbookExploreDeviceFrame(
            height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
            child: WidgetbookExploreScope(child: screen),
          ),
        ),
      ),
    ],
  );
}
