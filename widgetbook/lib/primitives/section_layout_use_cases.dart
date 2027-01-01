import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Nested body paint extents',
  type: CatchFieldInteractionPlaneScope,
  path: '[Core patterns]/Section layout',
)
Widget fieldInteractionPlaneLayoutStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Page-owned field paint',
      catalogId: 'catch.field.interaction_plane_scope',
      children: [
        for (final nested in [false, true]) ...[
          CatchText(
            nested ? 'Nested page gutter' : 'Single page gutter',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
          Builder(
            builder: (context) {
              final body = CatchPageBody(
                padding: const EdgeInsets.symmetric(
                  horizontal: CatchSpacing.s6,
                ),
                child: CatchSection(
                  children: [
                    CatchField<String>.control(
                      copy: catchFieldCopy(context.l10n),
                      title: 'Reminder',
                      disclosureMode: CatchFieldMode.localExpanded,
                      body: 'Before',
                      child: CatchChoiceInput<String>(
                        values: const ['Before', 'After'],
                        itemLabelBuilder: (value) => value,
                        selected: const {'Before'},
                        mode: CatchChipMode.single,
                        autoClose: true,
                        onChanged: (_) {},
                      ),
                    ),
                  ],
                ),
              );
              return nested
                  ? CatchPageBody(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CatchSpacing.s4,
                      ),
                      child: body,
                    )
                  : body;
            },
          ),
        ],
      ],
    );

@widgetbook.UseCase(
  name: 'Terminal space with and without the shell',
  type: CatchScrollTerminalGap,
  path: '[Core patterns]/Section layout',
)
Widget sliverTerminalPaddingStates(
  BuildContext context,
) => WidgetbookCatalogFrame(
  title: 'Sliver terminal space',
  catalogId: 'catch.screen_body.scroll_terminal_gap',
  children: [
    for (final includeShell in [false, true]) ...[
      CatchText(
        includeShell ? 'With shell clearance' : 'On its own',
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.primary,
      ),
      WidgetbookViewportFrame.device(
        size: const Size(
          WidgetbookPreviewLayout.standardContractWidth,
          WidgetbookPreviewLayout.layoutStageTallHeight,
        ),
        child: CatchTabViewportScope(
          index: 0,
          bottomOverlayInset: WidgetbookPreviewLayout.floatingBarStandInHeight,
          bottomBarPlacement: CatchTabViewportScopePlacement.floating,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: WidgetbookPreviewLayout.shortContentStandInHeight,
                  child: ColoredBox(
                    color: CatchTokens.of(context).primarySoft,
                    child: Center(
                      child: CatchText(
                        'Last content',
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.primary,
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: CatchScrollTerminalGap(includeSafeArea: includeShell),
              ),
              SliverToBoxAdapter(
                child: CatchText(
                  'End of clearance',
                  align: TextAlign.center,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  ],
);
