import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// The internal renderer is named for corpus coverage; the specimen below
// draws it directly, since screens never reach it.
// ignore: implementation_imports
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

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
          padding: CatchInsets.contentRelaxed,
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
          padding: CatchInsets.contentRelaxed,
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
  type: CatchTicket,
  path: '[Core primitives]/Entity material',
)
Widget catchTicketContractStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookContractFrame(
    title: 'Ticket material',
    contractId: 'catch.ticket',
    states: const ['compact', 'expanded', 'large-text', 'card'],
    children: [
      WidgetbookContractStateCard(
        label: 'card recipe',
        child: SizedBox(
          width: WidgetbookPreviewLayout.ticketPreviewWidth,
          child: CatchTicket.card(
            onTap: () {},
            mediaBuilder: (context, _) => ColoredBox(
              color: t.bg,
              child: Center(
                child: Text(
                  'Card media',
                  style: CatchTextStyles.statusLabel(context, color: t.ink),
                ),
              ),
            ),
            bodyBuilder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Card body',
                  style: CatchTextStyles.statusLabel(context, color: t.ink),
                ),
                gapH8,
                Text(
                  'Width-driven ticket with a notched outline',
                  style: CatchTextStyles.supporting(context, color: t.ink2),
                ),
              ],
            ),
          ),
        ),
      ),
      for (final height in [359.0, 360.0])
        WidgetbookContractStateCard(
          label: '${height.toInt()} px hero',
          child: WidgetbookViewportFrame.device(
            size: Size(WidgetbookPreviewLayout.ticketPreviewWidth, height),
            child: CatchTicket.hero(
              mediaBuilder: (context, compact) => ColoredBox(
                color: t.bg,
                child: Center(
                  child: Text(
                    compact ? 'Compact visual' : 'Expanded visual',
                    style: CatchTextStyles.statusLabel(context, color: t.ink),
                  ),
                ),
              ),
              bodyBuilder: (context, compact) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    compact ? 'Compact body' : 'Expanded body',
                    style: CatchTextStyles.statusLabel(context, color: t.ink),
                  ),
                  gapH8,
                  Text(
                    'Admission confirmed',
                    style: CatchTextStyles.supporting(context, color: t.ink2),
                  ),
                ],
              ),
            ),
          ),
        ),
      WidgetbookContractStateCard(
        label: 'Perforation geometry and color',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CatchTicketDivider(
              height: WidgetbookPreviewLayout.ticketDividerPreviewHeight,
              notchRadius: 14,
              lineColor: t.primary,
            ),
            for (final radius in [4.0, 10.0, 14.0])
              CustomPaint(
                size: const Size(
                  WidgetbookPreviewLayout.perforationSampleWidth,
                  WidgetbookPreviewLayout.perforationSampleHeight,
                ),
                painter: CatchTicketPerforationPainter(
                  lineColor: t.line2,
                  notchRadius: radius,
                ),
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
    'compact',
    'medium',
    'expanded',
    'expanded-falls-back-to-medium',
    'missing-overrides-use-compact',
    'large-text',
    'below-breakpoint',
    'at-breakpoint',
    'above-breakpoint',
    'local-cross-axis-width',
    'width-capped',
    'local-height',
    'safe-area-metrics',
  ],
  children: [
    for (final width in [599.0, 600.0, 839.0, 840.0])
      WidgetbookContractStateCard(
        label: '${width.toInt()} px available width',
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: CatchViewport(
              compactBuilder: (_) => CatchSurface(
                child: CatchText(
                  'Compact layout',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
              mediumBuilder: (_) => CatchSurface(
                child: CatchText(
                  'Medium layout',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
              expandedBuilder: (_) => CatchSurface(
                child: CatchText(
                  'Expanded layout',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    for (final provideMedium in [true, false])
      WidgetbookContractStateCard(
        label: provideMedium
            ? 'Expanded falls back to medium'
            : 'All widths fall back to compact',
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: GeneratedCatchWindowSizeTokens.expandedMinWidth,
            child: CatchViewport(
              compactBuilder: (_) => CatchSurface(
                child: CatchText(
                  'Compact fallback',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
              mediumBuilder: provideMedium
                  ? (_) => CatchSurface(
                      child: CatchText(
                        'Medium fallback',
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.primary,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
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
        label: '${width.toInt()} px local sliver width',
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            height: WidgetbookPreviewLayout.sliverSweepHeight,
            child: CustomScrollView(
              slivers: [
                CatchViewport.sliver(
                  sliverBuilder: (context, viewport) => SliverToBoxAdapter(
                    child: CatchSurface(
                      child: CatchText(
                        '${viewport.width.toInt()} px · ${viewport.sizeClass.name}',
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    for (final maximum in [240.0, 520.0])
      WidgetbookContractStateCard(
        label: '${maximum.toInt()} px scene cap with safe-area metrics',
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(
              top: WidgetbookPreviewLayout.previewTopSafeAreaInset,
              bottom: WidgetbookPreviewLayout.previewBottomSafeAreaInset,
            ),
          ),
          child: SizedBox(
            height: WidgetbookPreviewLayout.layoutStageHeight,
            child: CatchViewport.scene(
              maxWidth: maximum,
              builder:
                  (
                    BuildContext context,
                    CatchViewportSceneData viewport,
                  ) => CatchSurface(
                    child: CatchText(
                      '${viewport.width.toInt()} × ${viewport.height.toInt()}\n'
                      'Insets ${viewport.mediaPadding.top.toInt()} / '
                      '${viewport.mediaPadding.bottom.toInt()}',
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
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchDivider',
    contractId: 'catch.section.divider',
    states: const [
      'section',
      'field-section',
      'field-row',
      'vertical',
      'default',
      'color-override',
    ],
    children: [
      const WidgetbookContractStateCard(
        label: 'horizontal rules',
        child: Column(
          spacing: CatchSpacing.s4,
          children: [
            CatchDivider.section(),
            CatchDivider.fieldSection(),
            CatchDivider.fieldRow(),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'divider colors',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CatchDivider.vertical(),
            const SizedBox(width: CatchSpacing.s2),
            CatchDivider.vertical(color: t.primary),
          ],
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
      'flight',
    ],
    children: [
      for (final pose in const [
        ('initial', CatchRevealViewportVariant.content, 0.0, false),
        ('mid-transition', CatchRevealViewportVariant.content, 0.5, false),
        ('settled', CatchRevealViewportVariant.content, 1.0, false),
        ('mid-reveal', CatchRevealViewportVariant.stationaryMedia, 0.5, false),
        ('reduced-motion', CatchRevealViewportVariant.content, 0.0, true),
        ('flight', CatchRevealViewportVariant.flight, 0.5, false),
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
