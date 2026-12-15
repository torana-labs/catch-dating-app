import 'package:catch_dating_app/explore/presentation/explore_body.dart';
import 'package:catch_dating_app/explore/presentation/explore_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import 'fixtures.dart';

@widgetbook.UseCase(
  name: 'Event card states',
  type: ExploreEventCard,
  path: '[Explore]/Sections',
)
Widget exploreEventCardStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'ExploreEventCard',
    catalogId: 'card.explore.event',
    children: [
      for (final variant in [
        CatchEventCardVariant.cover,
        CatchEventCardVariant.compact,
      ])
        for (final item in widgetbookExploreFeedItems.take(2))
          WidgetbookPageStateCard(
            label: '${variant.name}, ${item.event.eventFormat.label}',
            child: Center(
              child: SizedBox(
                width: WidgetbookPreviewLayout.surfaceCardWidth,
                child: ExploreEventCard(
                  entry: ExploreEntry.catchEvent(item),
                  now: widgetbookExploreNow,
                  variant: variant,
                  onTap: () {},
                ),
              ),
            ),
          ),
    ],
  );
}
