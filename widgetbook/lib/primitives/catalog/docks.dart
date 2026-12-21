import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_frame.dart';
import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchDock,
  path: '[Core catalog]/Sheets and footers',
)
Widget catchDockCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchDock',
    catalogId: 'catch.bottom_action',
    children: [
      WidgetbookCatalogStateCard(
        label: 'custom controls',
        child: CatchDock.custom(
          placement: CatchDockPlacement.bar,
          child: Row(
            children: [
              Expanded(
                child: CatchSearchField(
                  copy: catchSearchFieldCopy(context.l10n),
                  value: '',
                ),
              ),
              gapW12,
              CatchIconAction(
                onPressed: widgetbookNoop,
                child: Icon(CatchIcons.send),
              ),
            ],
          ),
        ),
      ),
      WidgetbookCatalogStateCard(
        label: 'summary / header / footer',
        child: CatchDock(
          placement: CatchDockPlacement.bar,
          primary: CatchDockAction(
            label: 'Book spot',
            onPressed: widgetbookNoop,
            emphasis: CatchDockActionEmphasis.accent,
          ),
          summary: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('₹799', style: CatchTextStyles.titleL(context)),
              Text('incl. coffee', style: CatchTextStyles.supporting(context)),
            ],
          ),
          header: Text(
            'Matching opens after check-in',
            textAlign: TextAlign.center,
            style: CatchTextStyles.supporting(context),
          ),
          footer: Text(
            'Refundable until 24 hours before start.',
            textAlign: TextAlign.center,
            style: CatchTextStyles.supporting(context),
          ),
        ),
      ),
      const WidgetbookCatalogStateCard(
        label: 'loading / disabled',
        child: Column(
          children: [
            CatchDock(
              placement: CatchDockPlacement.bar,
              primary: CatchDockAction(label: 'Joining', loading: true),
            ),
            gapH12,
            CatchDock(
              placement: CatchDockPlacement.bar,
              primary: CatchDockAction(label: 'Sold out'),
            ),
          ],
        ),
      ),
      WidgetbookCatalogStateCard(
        label: 'dockless form actions over scrolling content',
        child: SizedBox(
          height: WidgetbookPreviewLayout.dockStageHeight,
          child: CatchBottomActionOverlay(
            body: ListView(
              padding: CatchInsets.formStepBodyWithBottomActions,
              children: [
                for (var index = 0; index < 5; index++) ...[
                  Text('Scrolling form row ${index + 1}'),
                  const Divider(),
                  gapH24,
                ],
              ],
            ),
            actions: CatchButton(
              label: 'Continue',
              onPressed: widgetbookNoop,
              fullWidth: true,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchSheetDragIndicator,
  path: '[Core catalog]/Sheets and footers',
)
Widget catchBottomSheetGrabberCatalogStates(BuildContext context) {
  return const WidgetbookCatalogFrame(
    title: 'CatchSheetDragIndicator',
    catalogId: 'core.widgets.catch_bottom_sheet_grabber',
    children: [
      WidgetbookCatalogStateCard(
        label: 'default / wide',
        child: Column(
          children: [
            CatchSheetDragIndicator(),
            SizedBox(height: CatchSpacing.s4),
            CatchSheetDragIndicator(
              width: WidgetbookPreviewLayout.catalogSheetGrabberWidth,
              height: WidgetbookPreviewLayout.catalogSheetGrabberHeight,
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchShareCardSheet,
  path: '[Core catalog]/Sheets and footers',
)
Widget catchShareCardSheetCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchShareCardSheet',
    catalogId: 'core.widgets.catch_share_card_sheet',
    children: [
      WidgetbookCatalogStateCard(
        label: 'card preview / share action',
        child: CatchShareCardSheet(
          captureKey: GlobalKey(),
          onShare: (_) {},
          buttonLabel: 'Share card',
          footnote: 'Preview rendered through RepaintBoundary.',
          media: SizedBox(
            width: WidgetbookPreviewLayout.compactComponentWidth,
            child: WidgetbookFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CatchKickerText(label: 'Tonight'),
                  gapH8,
                  Text(
                    'Bandra easy 5K',
                    style: CatchTextStyles.titleL(context),
                  ),
                  gapH6,
                  Text(
                    'A social run with coffee after.',
                    style: CatchTextStyles.supporting(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Sharing state',
  type: CatchShareCardSheet,
  path: '[Core catalog]/Sheets and footers',
)
Widget catchShareCardSheetSharingState(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Sharing a card',
      catalogId: 'catch.sheet.share_card',
      children: [
        CatchShareCardSheet(
          captureKey: GlobalKey(),
          buttonLabel: 'Share card',
          footnote: 'Preparing the card for the system share sheet.',
          isSharing: true,
          onShare: (_) {},
          media: WidgetbookFrame(
            child: CatchText(
              'Card preview',
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.primary,
            ),
          ),
        ),
      ],
    );
