import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Top anchored menu',
  type: CatchMenu,
  path: '[Core primitives]/Menus',
)
Widget catchMenuAnchorTop(BuildContext context) =>
    const WidgetbookMenuAnchorCanvas(alignment: Alignment.topCenter);

@widgetbook.UseCase(
  name: 'Bottom anchored menu',
  type: CatchMenu,
  path: '[Core primitives]/Menus',
)
Widget catchMenuAnchorBottom(BuildContext context) =>
    const WidgetbookMenuAnchorCanvas(alignment: Alignment.bottomCenter);

/// Bounded canvas for the real menu's overlay placement and scrolling.
class WidgetbookMenuAnchorCanvas extends StatelessWidget {
  const WidgetbookMenuAnchorCanvas({super.key, required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return WidgetbookCatalogFrame(
      title: 'CatchMenu.anchored',
      catalogId: 'catch.menu',
      children: [
        SizedBox(
          height: WidgetbookPreviewLayout.menuStageHeight,
          child: CatchTabViewportScope(
            index: 0,
            bottomOverlayInset: 100,
            bottomBarPlacement: CatchTabViewportScopePlacement.floating,
            child: Padding(
              padding: const EdgeInsets.only(
                top: CatchSpacing.s10,
                bottom: WidgetbookPreviewLayout.menuStageBottomInset,
              ),
              child: Align(
                alignment: alignment,
                child: SizedBox(
                  width: WidgetbookPreviewLayout.menuAnchorWidth,
                  child: WidgetbookOpenMenuScope(
                    builder: (context, controller) => CatchMenu<int>.anchored(
                      controller: controller,
                      items: [
                        for (var index = 0; index < 20; index++)
                          CatchMenuItem(
                            value: index,
                            label: 'Option ${index + 1}',
                            selected: index == 0,
                            variant: CatchMenuItemVariant.choice,
                          ),
                      ],
                      onSelected: (_, _) => controller.close(),
                      builder: (context, controller, child) => CatchButton.text(
                        label: 'Open menu',
                        onPressed: controller.open,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
