import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// The internal renderer is named for corpus coverage; the specimen below
// draws it directly, since screens never reach it.
// ignore: implementation_imports
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Component paint',
  type: CatchPaintSurface,
  path: '[Core primitives]/Surfaces',
)
Widget catchInternalPaintSurfaceContract(BuildContext context) {
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchPaintSurface',
    contractId: 'catch.surface.paint',
    states: const [
      'surface',
      'raised',
      'primary-soft',
      'transparent',
      'tappable',
      'semantic-border',
      'focused',
      'elevated',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'surface',
        child: _SurfaceSpec(tone: CatchSurfaceTone.surface),
      ),
      WidgetbookContractStateCard(
        label: 'raised',
        child: _SurfaceSpec(tone: CatchSurfaceTone.raised),
      ),
      WidgetbookContractStateCard(
        label: 'primary-soft',
        child: _SurfaceSpec(tone: CatchSurfaceTone.primarySoft),
      ),
      WidgetbookContractStateCard(
        label: 'transparent',
        child: WidgetbookContractPhotoPanel(
          child: _SurfaceSpec(
            tone: CatchSurfaceTone.transparent,
            borderColor: t.surface,
            foregroundColor: t.surface,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'tappable',
        child: _SurfaceSpec(
          tone: CatchSurfaceTone.surface,
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'semantic-border',
        child: CatchPaintSurface(
          borderRole: CatchBorderRole.boundary,
          padding: const EdgeInsets.all(CatchSpacing.s5),
          child: CatchText(
            'Boundary role resolves color and width together.',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'focused',
        child: CatchPaintSurface(
          borderRole: CatchBorderRole.focus,
          padding: const EdgeInsets.all(CatchSpacing.s5),
          child: CatchText(
            'Focus role is intentionally thicker and geometry-stable.',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'elevated',
        child: const WidgetbookContractWrap(
          children: [
            _SurfaceSpec(label: 'Card', emphasis: CatchSurfaceEmphasis.subtle),
            _SurfaceSpec(
              label: 'Raised',
              emphasis: CatchSurfaceEmphasis.raised,
            ),
            _SurfaceSpec(
              label: 'Overlay',
              emphasis: CatchSurfaceEmphasis.floating,
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchViewport,
  path: '[Core primitives]/Layout',
)
Widget catchViewportContractStates(
  BuildContext context,
) => WidgetbookContractFrame(
  title: 'Viewport layouts',
  contractId: 'catch.viewport',
  states: const [
    'below-breakpoint',
    'at-breakpoint',
    'above-breakpoint',
    'local-cross-axis-width',
  ],
  children: [
    for (final width in [319.0, 320.0, 321.0])
      WidgetbookContractStateCard(
        label: '${width.toInt()} px at a 320 px local breakpoint',
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: width,
            child: CatchViewport.atWidth(
              breakpoint: 320,
              compactBuilder: (_) => CatchSurface(
                child: CatchText(
                  'Compact component',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
              expandedBuilder: (_) => CatchSurface(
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
    for (final width in [320.0, 600.0, 840.0])
      WidgetbookContractStateCard(
        label: '${width.toInt()} px local width',
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: CatchViewport.box(
              builder: (context, viewport) => CatchSurface(
                child: CatchText(
                  '${viewport.width.toInt()} px · ${viewport.sizeClass.name}',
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

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchDivider,
  path: '[Core primitives]/Data display',
)
Widget catchDividerContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchDivider',
    contractId: 'catch.section.divider',
    states: const ['section', 'field-row'],
    children: [
      const WidgetbookContractStateCard(
        label: 'horizontal rules',
        child: Column(
          spacing: CatchSpacing.s4,
          children: [CatchDivider.section(), CatchDivider.fieldRow()],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRevealViewport,
  path: '[Core primitives]/Motion',
)
Widget catchMotionViewportContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'Motion viewport',
    contractId: 'catch.motion_viewport',
    states: const [
      'initial',
      'mid-transition',
      'settled',
      'mid-reveal',
      'reduced-motion',
    ],
    children: [
      for (final pose in const [
        ('initial', CatchRevealViewportVariant.content, 0.0, false),
        ('mid-transition', CatchRevealViewportVariant.content, 0.5, false),
        ('settled', CatchRevealViewportVariant.content, 1.0, false),
        ('mid-reveal', CatchRevealViewportVariant.stationaryMedia, 0.5, false),
        ('reduced-motion', CatchRevealViewportVariant.content, 0.0, true),
      ])
        WidgetbookContractStateCard(
          label: pose.$1,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: pose.$4),
            child: SizedBox(
              height: WidgetbookPreviewLayout.revealStageHeight,
              width: double.infinity,
              child: CatchRevealViewport(
                variant: pose.$2,
                animation: AlwaysStoppedAnimation<double>(pose.$3),
                child: CatchSurface(
                  child: CatchText(
                    'Route content',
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
}

class _SurfaceSpec extends StatelessWidget {
  const _SurfaceSpec({
    this.label = 'Preview surface',
    this.tone = CatchSurfaceTone.surface,
    this.emphasis = CatchSurfaceEmphasis.flat,
    this.borderColor,
    this.foregroundColor,
    this.onTap,
  });

  final String label;
  final CatchSurfaceTone tone;
  final CatchSurfaceEmphasis emphasis;
  final Color? borderColor;
  final Color? foregroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final color = foregroundColor ?? t.ink;

    return CatchPaintSurface(
      tone: tone,
      emphasis: emphasis,
      borderSpec: CatchBorder.resolve(
        t,
        CatchBorderRole.separator,
        color: borderColor,
      ),
      onTap: onTap,
      width: MediaQuery.textScalerOf(context).scale(1) >= 2
          ? WidgetbookPreviewLayout.mediumComponentWidth
          : WidgetbookPreviewLayout.surfaceSpecWidth,
      padding: CatchInsets.content,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: CatchTextStyles.bodyInput(context, color: color)),
          const SizedBox(height: CatchSpacing.s2),
          Text(
            onTap == null ? 'Static panel' : 'Tap target',
            style: CatchTextStyles.supporting(
              context,
              color: color.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
  }
}
