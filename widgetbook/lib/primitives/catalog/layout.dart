import 'package:catch_consumer_app/routing/shell/app_shell_active_tab.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_frame.dart';
import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchDivider,
  path: '[Core catalog]/Layout',
)
Widget catchDividerCatalogStates(BuildContext context) {
  return const WidgetbookCatalogFrame(
    title: 'CatchDivider',
    catalogId: 'core.widgets.catch_divider',
    children: [
      WidgetbookCatalogStateCard(
        label: 'section / field row',
        child: Column(
          children: [
            CatchDivider.section(),
            SizedBox(height: CatchSpacing.s4),
            CatchDivider.fieldRow(),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Page insets',
  type: CatchPageBody,
  path: '[Core catalog]/Layout',
)
Widget catchPageBodyCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'Page insets',
    catalogId: 'catch.screen_body',
    children: [
      WidgetbookCatalogStateCard(
        label: 'standard body insets',
        child: SizedBox(
          height: WidgetbookPreviewLayout.insetPreviewHeight,
          child: ColoredBox(
            color: CatchTokens.of(context).raised,
            child: CatchPageBody(
              child: widgetbookCatalogTextData('Page content'),
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Form step insets',
  type: CatchPageBody,
  path: '[Core catalog]/Layout',
)
Widget catchFormStepBodyCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'Form step insets',
    catalogId: 'catch.screen_body',
    children: [
      WidgetbookCatalogStateCard(
        label: 'form-step insets',
        child: SizedBox(
          height: WidgetbookPreviewLayout.insetPreviewHeight,
          child: ColoredBox(
            color: CatchTokens.of(context).raised,
            child: CatchPageBody.formStep(
              child: widgetbookCatalogTextData('Form step content'),
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchScrollTerminalGap,
  path: '[Core catalog]/Layout',
)
Widget catchScrollTerminalGapCatalogStates(BuildContext context) {
  const safeBottom = CatchSpacing.s5;
  const previewMediaQuery = MediaQueryData(
    padding: EdgeInsets.only(bottom: safeBottom),
    viewPadding: EdgeInsets.only(bottom: safeBottom),
  );
  final t = CatchTokens.of(context);

  Widget clearanceBand(String measurement) {
    return Stack(
      children: [
        ColoredBox(
          color: t.primary.withValues(alpha: 0.12),
          child: const SizedBox(
            width: double.infinity,
            child: CatchScrollTerminalGap(),
          ),
        ),
        Positioned.fill(
          child: Center(
            child: Text(
              measurement,
              style: CatchTextStyles.supporting(context, color: t.primary),
            ),
          ),
        ),
      ],
    );
  }

  Widget sample({
    required String label,
    required String description,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CatchText(label, variant: CatchTextVariant.bodyLead),
        gapH4,
        Text(description, style: CatchTextStyles.supporting(context)),
        gapH8,
        ClipRRect(
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          child: child,
        ),
      ],
    );
  }

  return WidgetbookCatalogFrame(
    title: 'Terminal scroll space',
    catalogId: 'catch.screen_body.scroll_terminal_gap',
    children: [
      WidgetbookCatalogStateCard(
        label: 'floating / anchored / no shell',
        description:
            'The colored band is the real terminal spacer. Each state uses '
            'the same default breathing room.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sample(
              label: 'iOS floating shell',
              description: 'Consumes the complete floating tab obstruction.',
              child: Theme(
                data: Theme.of(context).copyWith(platform: TargetPlatform.iOS),
                child: MediaQuery(
                  data: previewMediaQuery,
                  child: Builder(
                    builder: (context) {
                      final overlay = CatchTabBar.reservedBottomInset(context);
                      final total = overlay + CatchSpacing.screenPb;
                      return CatchTabViewportScope(
                        index: appShellHomeTabIndex,
                        bottomOverlayInset: overlay,
                        bottomBarPlacement:
                            CatchTabViewportScopePlacement.floating,
                        child: clearanceBand(
                          '${total.toStringAsFixed(0)} px · overlay + breathing',
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            gapH16,
            sample(
              label: 'Android anchored shell',
              description:
                  'The scaffold reserves the bar; this adds breathing.',
              child: MediaQuery(
                data: previewMediaQuery,
                child: CatchTabViewportScope(
                  index: appShellHomeTabIndex,
                  bottomBarPlacement: CatchTabViewportScopePlacement.anchored,
                  child: clearanceBand(
                    '${CatchSpacing.screenPb.toStringAsFixed(0)} px · breathing',
                  ),
                ),
              ),
            ),
            gapH16,
            sample(
              label: 'No shell chrome',
              description: 'Preserves the safe area, then adds breathing.',
              child: MediaQuery(
                data: previewMediaQuery,
                child: clearanceBand(
                  '${(safeBottom + CatchSpacing.screenPb).toStringAsFixed(0)} '
                  'px · safe area + breathing',
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchRevealViewport,
  path: '[Core catalog]/Motion',
)
Widget catchMapRevealTransitionCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchRevealViewport.stationary',
    catalogId: 'core.motion.catch_map_reveal_transition',
    children: [
      for (final reducedMotion in [false, true])
        WidgetbookCatalogStateCard(
          label: reducedMotion ? 'reduced motion' : 'paper veil / mid reveal',
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reducedMotion),
            child: SizedBox(
              height: CatchLayout.distanceRingDefaultSize,
              child: CatchRevealViewport.stationary(
                animation: const AlwaysStoppedAnimation<double>(0.58),
                child: WidgetbookFrame(
                  child: Center(
                    child: CatchText(
                      'Native map remains stationary below the veil.',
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
  );
}

@widgetbook.UseCase(
  name: 'Local breakpoint',
  type: CatchViewport,
  path: '[Core catalog]/Layout',
)
Widget catchViewportBreakpointCatalogStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Local breakpoint',
      catalogId: 'catch.viewport',
      children: [
        for (final width in [319.0, 320.0, 321.0])
          WidgetbookCatalogStateCard(
            label: '${width.toInt()} px at a 320 px component breakpoint',
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: width,
                child: CatchViewport.atWidth(
                  breakpoint: 320,
                  compactBuilder: (_) => WidgetbookFrame(
                    child: CatchText(
                      'Compact component',
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.primary,
                    ),
                  ),
                  expandedBuilder: (_) => WidgetbookFrame(
                    child: CatchText(
                      'Expanded component',
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
