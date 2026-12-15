import 'package:catch_dating_app/explore/presentation/explore_feed_view_model.dart';
import 'package:catch_dating_app/explore/presentation/explore_map_screen.dart';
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
  name: 'Map route states',
  type: ExploreMapScreen,
  path: '[Explore]/Sections',
)
Widget exploreMapRouteStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'ExploreMapScreen',
    catalogId: 'section.explore.map_route',
    children: [
      WidgetbookPageStateCard(
        label: 'wide window, picked event',
        child: WidgetbookViewportFrame.constrainedDevice(
          size: const Size(
            WidgetbookPreviewLayout.desktopChromeWidth,
            WidgetbookPreviewLayout.desktopChromeHeight,
          ),
          child: WidgetbookExploreScope(
            child: ExploreMapScreen(
              enableNetworkTiles: false,
              initialSelectedEventId: widgetbookExploreFeedItems.first.event.id,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'pins ready',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.defaultPhonePreviewHeight,
          child: WidgetbookExploreScope(
            child: const ExploreMapScreen(enableNetworkTiles: false),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'selected event card',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.defaultPhonePreviewHeight,
          child: WidgetbookExploreScope(
            child: ExploreMapScreen(
              enableNetworkTiles: false,
              initialSelectedEventId: widgetbookExploreFeedItems.first.event.id,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.feedbackViewportHeight,
          child: WidgetbookExploreScope(
            feed: const AsyncLoading<ExploreFeedViewModel>(),
            child: const ExploreMapScreen(enableNetworkTiles: false),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.feedbackViewportHeight,
          child: WidgetbookExploreScope(
            feed: const AsyncData(ExploreFeedViewModel(items: [])),
            child: const ExploreMapScreen(enableNetworkTiles: false),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'no exact pins',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.feedbackViewportHeight,
          child: WidgetbookExploreScope(
            feed: AsyncData(
              ExploreFeedViewModel(
                items: [
                  ExploreEventItem(
                    event: widgetbookExploreFeedItems.first.event.copyWith(
                      meetingLocation: null,
                    ),
                    organizer: widgetbookExploreFeedItems.first.organizer,
                    availability: widgetbookExploreFeedItems.first.availability,
                    distanceFromUserKm:
                        widgetbookExploreFeedItems.first.distanceFromUserKm,
                  ),
                ],
              ),
            ),
            child: const ExploreMapScreen(enableNetworkTiles: false),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'error',
        child: WidgetbookExploreDeviceFrame(
          height: WidgetbookPreviewLayout.feedbackViewportHeight,
          child: WidgetbookExploreScope(
            feed: AsyncError<ExploreFeedViewModel>(
              StateError('Widgetbook map feed failed'),
              StackTrace.empty,
            ),
            child: const ExploreMapScreen(enableNetworkTiles: false),
          ),
        ),
      ),
    ],
  );
}
