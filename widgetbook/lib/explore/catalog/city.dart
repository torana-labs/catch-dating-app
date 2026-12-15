import 'package:catch_dating_app/explore/presentation/widgets/explore_city_picker.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'fixtures.dart';

@widgetbook.UseCase(
  name: 'City button states',
  type: ExploreCityButton,
  path: '[Explore]/Controls',
)
Widget exploreCityButtonStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'ExploreCityButton',
    catalogId: 'control.explore.city_trigger',
    children: [
      WidgetbookPageStateCard(
        label: 'ready',
        child: Center(
          child: ExploreCityButton(
            state: widgetbookExploreCityPickerState(),
            onSelected: widgetbookExploreNoopCity,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'city list loading',
        child: Center(
          child: ExploreCityButton(
            state: widgetbookExploreCityPickerState(
              cities: const [],
              cityListLoading: true,
            ),
            onSelected: widgetbookExploreNoopCity,
          ),
        ),
      ),
    ],
  );
}
