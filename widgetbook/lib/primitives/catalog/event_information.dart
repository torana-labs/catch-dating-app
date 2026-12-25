import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_test_support/activity_style_samples.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Contact states',
  type: CatchPersonLayout,
  path: '[Core catalog]/Event detail',
)
Widget eventDetailHostCardCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'Person layout with independent Field actions',
    catalogId: 'catch.person_row',
    children: [
      WidgetbookCatalogStateCard(
        label: 'actions / identity / color overrides',
        child: WidgetbookContractWrap(
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            SizedBox(
              width: WidgetbookPreviewLayout.mediaPanelWidth,
              child: CatchSection.rows(
                children: [
                  CatchField.navigate(
                    onActivate: widgetbookNoop,
                    secondaryAction: CatchFieldSecondaryAction.command(
                      label: 'Message host',
                      icon: CatchIcons.chat,
                      onActivate: widgetbookNoop,
                    ),
                    content: CatchPersonLayout(
                      avatarColors: ActivityPalette.resolve(
                        context,
                        ActivityKind.socialRun,
                      ).avatarColors,
                      name: 'Sunday sea-face crew',
                      supportingText: 'HOSTING SINCE FEB 2026 - BANDRA',
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: WidgetbookPreviewLayout.mediaPanelWidth,
              child: CatchSection.rows(
                children: [
                  CatchField.read(
                    content: CatchPersonLayout(
                      avatarColors: ActivityPalette.resolve(
                        context,
                        ActivityKind.dinner,
                      ).avatarColors,
                      name: 'Catch supper club',
                      supportingText: 'HOSTING SINCE MAR 2026',
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: WidgetbookPreviewLayout.mediaPanelWidth,
              child: CatchSurface(
                block: CatchSurfaceBlock.spotlight,
                color: CatchSurfaceColor.run,
                padding: CatchSurfacePadding.md,
                child: CatchSection.rows(
                  children: [
                    CatchField.navigate(
                      onActivate: widgetbookNoop,
                      content: CatchPersonLayout(
                        avatarColors: ActivityPalette.resolve(
                          context,
                          ActivityKind.pickleball,
                        ).avatarColors,
                        name: 'Courtside social',
                        supportingText: 'HOSTING SINCE JAN 2026 - REPLIES FAST',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
