import 'package:catch_events/parts/activity_map_pin.dart';
import 'package:catch_events/parts/event_activity_badge.dart';
import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_events/parts/event_backdrop_image.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_harness.dart';

const _activitySamples = <ActivityKind>[
  ActivityKind.socialRun,
  ActivityKind.pickleball,
  ActivityKind.dinner,
];

@widgetbook.UseCase(
  name: 'Catalog states',
  type: ActivityMapPin,
  path: '[Core catalog]/Activity',
)
Widget catchActivityMapPinCatalogStates(BuildContext context) {
  return const WidgetbookCatalogFrame(
    title: 'ActivityMapPin',
    catalogId: 'core.widgets.activity_map_pin',
    children: [
      WidgetbookCatalogStateCard(
        label: 'resting / selected / dot alone',
        child: WidgetbookContractWrap(
          children: [
            ActivityMapPin(
              activityKind: ActivityKind.socialRun,
              label: 'Social run · Sun',
            ),
            ActivityMapPin(
              activityKind: ActivityKind.pickleball,
              selected: true,
              label: 'Pickleball · Sat',
            ),
            ActivityMapPin(activityKind: ActivityKind.dinner),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchDistanceOverlay,
  path: '[Core catalog]/Activity',
)
Widget catchDistanceOverlayLabelCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchDistanceOverlay.label',
    catalogId: 'catch.distance_ring',
    children: [
      WidgetbookCatalogStateCard(
        label: 'resting / tappable',
        child: WidgetbookContractWrap(
          children: [
            const CatchDistanceOverlay.label(label: '3 km'),
            CatchDistanceOverlay.label(label: '5 km', onTap: widgetbookNoop),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchHeroImage,
  path: '[Core catalog]/Media',
)
Widget catchHeroImageCatalogStates(BuildContext context) {
  return const WidgetbookCatalogFrame(
    title: 'CatchHeroImage',
    catalogId: 'catch.detail_media',
    children: [
      WidgetbookCatalogStateCard(
        label: 'fallback / no scrim',
        child: WidgetbookContractWrap(
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            SizedBox(
              width: WidgetbookPreviewLayout.surfaceCardWidth,
              height: WidgetbookPreviewLayout.compactCardHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(CatchRadius.md)),
                child: CatchHeroImage(),
              ),
            ),
            SizedBox(
              width: WidgetbookPreviewLayout.surfaceCardWidth,
              height: WidgetbookPreviewLayout.compactCardHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(CatchRadius.md)),
                child: CatchHeroImage(showScrim: false),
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
  type: CatchGradedImage,
  path: '[Core catalog]/Media',
)
Widget catchGradedImageCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'CatchGradedImage / CatchGrade',
    catalogId: 'core.widgets.catch_graded_image',
    children: [
      WidgetbookCatalogStateCard(
        label: 'raw / graded',
        child: WidgetbookContractWrap(
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            _GradeSample(label: 'Raw', graded: false),
            _GradeSample(label: 'Graded', graded: true),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Catalog states',
  type: EventBackdropImage,
  path: '[Core catalog]/Event cards',
)
Widget eventActivityBackdropCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'EventActivityVisualSpec / EventBackdropImage',
    catalogId: 'core.widgets.event_backdrop_image',
    children: [
      WidgetbookCatalogStateCard(
        label: 'patterns / dense / icon alignment',
        child: WidgetbookContractWrap(
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            for (final kind in _activitySamples)
              ClipRRect(
                borderRadius: BorderRadius.circular(CatchRadius.md),
                child: SizedBox(
                  width: WidgetbookPreviewLayout.narrowComponentWidth,
                  height: WidgetbookPreviewLayout.catalogThumbnailHeight,
                  child: EventBackdropImage(
                    visual: eventActivityVisual(kind, context: context),
                    dense: kind != ActivityKind.socialRun,
                    iconAlignment: kind == ActivityKind.dinner
                        ? Alignment.topRight
                        : Alignment.bottomRight,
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
  type: EventActivityBadge,
  path: '[Core catalog]/Event cards',
)
Widget eventVisualAtomsCatalogStates(BuildContext context) {
  final visual = eventActivityVisual(ActivityKind.pickleball, context: context);
  return WidgetbookCatalogFrame(
    title: 'Event visual atoms',
    catalogId: 'core.widgets.event_activity_badge',
    children: [
      WidgetbookCatalogStateCard(
        label: 'stamp / status pill',
        child: WidgetbookContractWrap(
          children: [
            EventActivityBadge(visual: visual),
            CatchBadge.ticketStatus(label: 'Going', color: visual.accent),
            CatchBadge.ticketStatus(
              label: 'Full',
              color: visual.accent,
              emphasis: CatchBadgeEmphasis.strong,
            ),
          ],
        ),
      ),
    ],
  );
}

class _GradeSample extends StatelessWidget {
  const _GradeSample({required this.label, required this.graded});

  final String label;
  final bool graded;

  @override
  Widget build(BuildContext context) {
    final child = Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: CatchTokens.of(context).primary),
        Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.all(CatchSpacing.s3),
            child: CatchBadge(label: label, tone: CatchBadgeTone.neutral),
          ),
        ),
      ],
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(CatchRadius.md),
      child: SizedBox(
        width: WidgetbookPreviewLayout.narrowComponentWidth,
        height: WidgetbookPreviewLayout.catalogSliverSpacerHeight,
        child: CatchGradedImage(enabled: graded, child: child),
      ),
    );
  }
}
