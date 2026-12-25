import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

import '../support/widgetbook_frame.dart';
import 'package:widgetbook_workspace/preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Fraction and absolute cap',
  type: CatchFractionalViewport,
  path: '[Core primitives]/Layout',
)
Widget fractionalWidthStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Fractional content width',
  catalogId: 'catch.screen_body.fractional_max_width',
  children: [
    for (final fraction in [0.5, 1.0])
      CatchFractionalViewport(
        fraction: fraction,
        maxWidth: 280,
        child: WidgetbookFrame(
          child: CatchText(
            'Fraction $fraction; maximum 280',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
        ),
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Editable pager content',
  type: CatchPagerFocusViewport,
  path: '[Core primitives]/Layout',
)
Widget pagerFocusStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Pager focus boundary',
  catalogId: 'catch.screen_body.pager_focus_boundary',
  children: const [
    CatchPagerFocusViewport(
      child: WidgetbookFrame(
        child: TextField(
          decoration: InputDecoration(labelText: 'Pager message'),
        ),
      ),
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Resting and transition poses',
  type: CatchRevealViewport,
  path: '[Core primitives]/Motion',
)
Widget revealViewportStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Fade and scale viewport',
  catalogId: 'catch.motion_viewport.fade_scale',
  children: [
    for (final value in [0.0, 0.5, 1.0])
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CatchText(
            'Progress $value',
            variant: CatchTextVariant.labelKicker,
            tone: CatchTextTone.secondary,
            maxLines: 1,
          ),
          gapH8,
          MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: CatchRevealViewport(
              animation: AlwaysStoppedAnimation<double>(value),
              child: WidgetbookFrame(
                child: CatchText(
                  'Route content',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
            ),
          ),
        ],
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Transparent hero material',
  type: CatchHeroViewport,
  path: '[Core primitives]/Motion',
)
Widget heroViewportStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Hero viewport',
  catalogId: 'catch.motion_viewport.hero',
  children: [
    CatchHeroViewport(
      tag: 'hero-viewport-catalog',
      child: WidgetbookFrame(
        child: CatchText(
          'Card flight surface',
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.primary,
        ),
      ),
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTabViewportScope,
  path: '[Core patterns]/Viewport',
)
Widget tabViewportContractStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Tab viewport',
      catalogId: 'catch.screen_body.tab_viewport_scope',
      children: [
        for (final placement in CatchTabViewportScopePlacement.values)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CatchText(
                placement.name,
                variant: CatchTextVariant.labelKicker,
                tone: CatchTextTone.secondary,
                maxLines: 1,
              ),
              gapH8,
              SizedBox(
                height: WidgetbookPreviewLayout.tabViewportStageHeight,
                child: WidgetbookFrame(
                  padding: CatchSurfacePadding.none,
                  child: CatchTabViewportScope(
                    index: 0,
                    bottomBarPlacement: placement,
                    bottomOverlayInset:
                        placement == CatchTabViewportScopePlacement.floating
                        ? 56
                        : 0,
                    child: CatchStateViewport(
                      child: ColoredBox(
                        color: CatchTokens.of(context).primarySoft,
                        child: Center(
                          child: CatchText(
                            'Visible state region',
                            align: TextAlign.center,
                            variant: CatchTextVariant.bodySmall,
                            tone: CatchTextTone.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
