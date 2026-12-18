import 'package:catch_consumer_app/catches/filters_screen.dart';
import 'package:material_ui/material_ui.dart';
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
