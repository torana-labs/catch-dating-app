import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Scrolling content and safe areas',
  type: CatchBottomActionOverlay,
  path: '[Core patterns]/Viewport',
)
Widget bottomActionOverlayStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Actions over scrolling content',
      catalogId: 'catch.bottom_action.overlay',
      children: [
        for (final safeBottom in [0.0, 34.0]) ...[
          CatchText(
            safeBottom == 0 ? 'No bottom inset' : 'Stacked + safe area',
            variant: CatchTextVariant.labelKicker,
            tone: CatchTextTone.secondary,
            maxLines: 1,
          ),
          SizedBox(
            height: WidgetbookPreviewLayout.dockStageHeight,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(padding: EdgeInsets.only(bottom: safeBottom)),
              child: CatchBottomActionOverlay(
                body: ListView(
                  padding: CatchInsets.formStepBodyWithBottomActions,
                  children: [
                    for (var index = 0; index < 8; index++) ...[
                      CatchText(
                        'Content row ${index + 1}',
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.primary,
                      ),
                      gapH24,
                    ],
                  ],
                ),
                meta: safeBottom == 0
                    ? null
                    : const Center(child: CatchBadge(label: 'Draft saved')),
                actions: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CatchButton(
                      label: 'Continue',
                      onPressed: () {},
                      fullWidth: true,
                    ),
                    if (safeBottom > 0) ...[
                      gapH8,
                      CatchButton(
                        label: 'Previous',
                        onPressed: () {},
                        variant: CatchButtonVariant.quiet,
                        fullWidth: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
