import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchMetricTile,
  path: '[Core catalog]/Data display',
)
Widget catchStatColumnCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchMetricTile',
    catalogId: 'core.widgets.catch_stat_column',
    children: [
      WidgetbookCatalogStateCard(
        label: 'tile / inline / with a note',
        child: const WidgetbookContractWrap(
          children: [
            CatchMetricTile.stat(value: '12', label: 'Going'),
            CatchMetricTile.stat(
              value: '4',
              label: 'Left',
              mode: CatchMetricTileMode.plain,
            ),
            CatchMetricTile.stat(
              value: '86%',
              label: 'Return rate',
              note: 'Up 4%',
              noteTone: CatchMetricTileTone.success,
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchAttributionRow,
  path: '[Core catalog]/Sheets and footers',
)
Widget catchAttributionRowCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchAttributionRow',
    catalogId: 'catch.sheet.share_card_footer',
    children: [
      WidgetbookCatalogStateCard(
        label: 'default',
        child: CatchAttributionRow(
          brandLabel: context.l10n.coreCatchShareCardFooterTextCatch,
          trailing: 'Curated social event',
        ),
      ),
      WidgetbookCatalogStateCard(
        label: 'long trailing',
        child: CatchAttributionRow(
          brandLabel: context.l10n.coreCatchShareCardFooterTextCatch,
          trailing: 'Hosted by The Longest Possible Club Collective',
        ),
      ),
    ],
  );
}
