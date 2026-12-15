import 'package:catch_dating_app/swipes/presentation/filters_screen.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Filters loading composition',
  type: FiltersBody,
  path: '[P1 product surfaces]/Catches/Sections',
)
Widget filtersContentSkeletonStates(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'FiltersBody.loading',
    contractId: 'screen.catches.filters.loading',
    children: [
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookCatchesDeviceFrame(child: FiltersBody.loading()),
      ),
    ],
  );
}
